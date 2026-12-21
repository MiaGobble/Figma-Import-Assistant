const { app, BrowserWindow, Tray, Menu, nativeImage, ipcMain, shell } = require("electron");
const path = require("path");
const fs = require("fs");
const http = require("http");
const { spawn } = require("child_process");
const Store = require("electron-store");

const DEFAULT_PORT = Number(process.env.FIGMA_SYNC_PORT || 3847);
const HEALTH_URL = `http://127.0.0.1:${DEFAULT_PORT}/health`;

const store = new Store({
	name: "sync-host-prefs",
	defaults: {
		enableOnStartup: true,
		allowInBackground: true,
		wasEnabled: false,
		enableMcp: false,
	},
});

/** @type {BrowserWindow | null} */
let mainWindow = null;
/** @type {Tray | null} */
let tray = null;
/** @type {import("child_process").ChildProcess | null} */
let relayChild = null;
let quitting = false;
let statusTimer = null;

function iconPath() {
	return path.join(__dirname, "assets", "icon.png");
}

function loadAppIcon() {
	const image = nativeImage.createFromPath(iconPath());
	return image.isEmpty() ? undefined : image;
}

function relayScriptPath() {
	const packaged = path.join(process.resourcesPath, "relay", "src", "server.js");
	if (app.isPackaged && fs.existsSync(packaged)) {
		return packaged;
	}
	return path.join(__dirname, "..", "relay", "src", "server.js");
}

function relayCwd() {
	const packaged = path.join(process.resourcesPath, "relay");
	if (app.isPackaged && fs.existsSync(packaged)) {
		return packaged;
	}
	return path.join(__dirname, "..", "relay");
}

function fetchHealth() {
	return new Promise((resolve) => {
		const req = http.get(HEALTH_URL, { timeout: 1500 }, (res) => {
			let raw = "";
			res.on("data", (chunk) => {
				raw += chunk;
			});
			res.on("end", () => {
				try {
					resolve({ ok: res.statusCode === 200, body: JSON.parse(raw || "{}") });
				} catch (_error) {
					resolve({ ok: false, body: null });
				}
			});
		});
		req.on("error", () => resolve({ ok: false, body: null }));
		req.on("timeout", () => {
			req.destroy();
			resolve({ ok: false, body: null });
		});
	});
}

function buildStatusPayload(health) {
	const running = Boolean(relayChild && !relayChild.killed) || Boolean(health && health.ok);
	const roles = (health && health.body && health.body.roles) || { figma: false, studio: false };
	const paired = Boolean(health && health.body && health.body.paired);
	let label = "Stopped";

	if (running && paired) {
		label = "Synced (Figma + Studio)";
	} else if (running && roles.figma && !roles.studio) {
		label = "Waiting for Studio…";
	} else if (running && roles.studio && !roles.figma) {
		label = "Waiting for Figma…";
	} else if (running) {
		label = "Enabled (no clients yet)";
	}

	return {
		running,
		paired,
		roles,
		label,
		port: DEFAULT_PORT,
		enableOnStartup: store.get("enableOnStartup") === true,
		allowInBackground: store.get("allowInBackground") === true,
		enableMcp: store.get("enableMcp") === true,
		mcpRunning: Boolean(health && health.body && health.body.mcp),
	};
}

async function pushStatus() {
	const health = await fetchHealth();
	const payload = buildStatusPayload(health);
	if (mainWindow && !mainWindow.isDestroyed()) {
		mainWindow.webContents.send("sync-status", payload);
	}
	updateTrayMenu(payload);
	return payload;
}

function stopStatusPolling() {
	if (statusTimer) {
		clearInterval(statusTimer);
		statusTimer = null;
	}
}

function startStatusPolling() {
	stopStatusPolling();
	statusTimer = setInterval(() => {
		pushStatus().catch(() => {});
	}, 1500);
	pushStatus().catch(() => {});
}

function killRelayChild() {
	if (!relayChild) {
		return;
	}

	const child = relayChild;
	relayChild = null;

	try {
		if (process.platform === "win32" && child.pid) {
			spawn("taskkill", ["/pid", String(child.pid), "/f", "/t"], {
				stdio: "ignore",
				windowsHide: true,
			});
		} else if (child.pid) {
			try {
				process.kill(-child.pid, "SIGTERM");
			} catch (_error) {
				child.kill("SIGTERM");
			}
		} else {
			child.kill("SIGTERM");
		}
	} catch (_error) {
		try {
			child.kill("SIGKILL");
		} catch (_inner) {
			// ignore
		}
	}
}

async function enableSync() {
	const health = await fetchHealth();
	if (health.ok) {
		store.set("wasEnabled", true);
		return pushStatus();
	}

	if (relayChild && !relayChild.killed) {
		return pushStatus();
	}

	const script = relayScriptPath();
	if (!fs.existsSync(script)) {
		throw new Error(`Relay server missing at ${script}`);
	}

	const runAsNode = app.isPackaged;
	relayChild = spawn(
		runAsNode ? process.execPath : "node",
		[script, String(DEFAULT_PORT)],
		{
			cwd: relayCwd(),
			env: {
				...process.env,
				FIGMA_SYNC_PORT: String(DEFAULT_PORT),
				FIGMA_SYNC_MCP: store.get("enableMcp") === true ? "1" : "0",
				...(runAsNode ? { ELECTRON_RUN_AS_NODE: "1" } : {}),
			},
			stdio: ["ignore", "pipe", "pipe", "ipc"],
			detached: process.platform !== "win32",
			windowsHide: true,
		}
	);

	relayChild.stdout.on("data", (chunk) => {
		console.log(String(chunk).trimEnd());
	});
	relayChild.stderr.on("data", (chunk) => {
		console.error(String(chunk).trimEnd());
	});
	relayChild.on("exit", () => {
		relayChild = null;
		store.set("wasEnabled", false);
		pushStatus().catch(() => {});
	});

	store.set("wasEnabled", true);

	for (let attempt = 0; attempt < 20; attempt += 1) {
		await new Promise((resolve) => setTimeout(resolve, 150));
		const next = await fetchHealth();
		if (next.ok) {
			break;
		}
	}

	return pushStatus();
}

function setMcpEnabled(enabled) {
	store.set("enableMcp", enabled);
	if (relayChild && relayChild.connected) {
		relayChild.send({ type: "setMcpEnabled", enabled });
	}
}

async function disconnectSync() {
	killRelayChild();
	store.set("wasEnabled", false);
	return pushStatus();
}

function applyStartupSettings() {
	const enableOnStartup = store.get("enableOnStartup") === true;
	const allowInBackground = store.get("allowInBackground") === true;

	try {
		app.setLoginItemSettings({
			openAtLogin: enableOnStartup,
			path: process.execPath,
			args: enableOnStartup && allowInBackground ? ["--hidden"] : [],
		});
	} catch (error) {
		console.warn("setLoginItemSettings failed", error);
	}

	if (process.platform === "linux") {
		writeLinuxAutostart(enableOnStartup, allowInBackground);
	}
}

function writeLinuxAutostart(enableOnStartup, allowInBackground) {
	try {
		const dir = path.join(app.getPath("home"), ".config", "autostart");
		const desktopPath = path.join(dir, "figma-import-assistant-sync-host.desktop");
		if (!enableOnStartup) {
			if (fs.existsSync(desktopPath)) {
				fs.unlinkSync(desktopPath);
			}
			return;
		}
		fs.mkdirSync(dir, { recursive: true });
		const execLine = allowInBackground
			? `"${process.execPath}" --hidden`
			: `"${process.execPath}"`;
		fs.writeFileSync(
			desktopPath,
			[
				"[Desktop Entry]",
				"Type=Application",
				"Version=1.0",
				"Name=Figma Importer Assistant Sync Host",
				`Exec=${execLine}`,
				"X-GNOME-Autostart-enabled=true",
				"Terminal=false",
				"",
			].join("\n"),
			"utf8"
		);
	} catch (error) {
		console.warn("Linux autostart write failed", error);
	}
}

function createWindow() {
	const icon = loadAppIcon();
	mainWindow = new BrowserWindow({
		width: 420,
		height: 680,
		resizable: false,
		maximizable: false,
		fullscreenable: false,
		title: "Figma Importer Assistant Sync Host",
		backgroundColor: "#232323",
		icon,
		show: false,
		webPreferences: {
			preload: path.join(__dirname, "preload.js"),
			contextIsolation: true,
			nodeIntegration: false,
			sandbox: true,
		},
	});

	mainWindow.setMenuBarVisibility(false);
	mainWindow.loadFile(path.join(__dirname, "index.html"));

	mainWindow.once("ready-to-show", () => {
		const launchedHidden =
			process.argv.includes("--hidden") ||
			Boolean(app.getLoginItemSettings && app.getLoginItemSettings().wasOpenedAtLogin && store.get("allowInBackground"));

		if (!launchedHidden) {
			mainWindow.show();
		}
		pushStatus().catch(() => {});
	});

	mainWindow.on("close", (event) => {
		if (quitting) {
			return;
		}
		if (store.get("allowInBackground") === true) {
			event.preventDefault();
			mainWindow.hide();
		}
	});
}

function updateTrayMenu(status) {
	if (!tray) {
		return;
	}

	const template = [
		{
			label: status ? `Status: ${status.label}` : "Status: …",
			enabled: false,
		},
		{ type: "separator" },
		{
			label: "Show Sync Host",
			click: () => {
				if (mainWindow) {
					mainWindow.show();
					mainWindow.focus();
				}
			},
		},
		{
			label: status && status.running ? "Disable Sync" : "Enable Sync",
			click: () => {
				const action = status && status.running ? disconnectSync() : enableSync();
				action.catch((error) => console.error(error));
			},
		},
		{ type: "separator" },
		{
			label: "Quit",
			click: () => {
				quitting = true;
				app.quit();
			},
		},
	];

	tray.setContextMenu(Menu.buildFromTemplate(template));
	tray.setToolTip(status ? `Sync Host · ${status.label}` : "Sync Host");
}

function createTray() {
	const icon = loadAppIcon() || nativeImage.createEmpty();
	tray = new Tray(icon.resize({ width: 16, height: 16 }));
	tray.on("click", () => {
		if (!mainWindow) {
			return;
		}
		if (mainWindow.isVisible()) {
			mainWindow.focus();
		} else {
			mainWindow.show();
		}
	});
	updateTrayMenu(null);
}

function shouldStartHidden() {
	if (process.argv.includes("--hidden")) {
		return true;
	}
	try {
		const login = app.getLoginItemSettings();
		return Boolean(login.wasOpenedAtLogin && store.get("allowInBackground"));
	} catch (_error) {
		return false;
	}
}

const gotLock = app.requestSingleInstanceLock();
if (!gotLock) {
	app.quit();
} else {
	app.on("second-instance", () => {
		if (mainWindow) {
			mainWindow.show();
			mainWindow.focus();
		}
	});

	app.whenReady().then(async () => {
		applyStartupSettings();
		createWindow();
		createTray();
		startStatusPolling();

		const startEnabled = store.get("enableOnStartup") === true || store.get("wasEnabled") === true;
		if (startEnabled) {
			try {
				await enableSync();
			} catch (error) {
				console.error("Failed to enable sync on launch", error);
			}
		}

		if (!shouldStartHidden() && mainWindow && !mainWindow.isVisible()) {
			mainWindow.show();
		}
	});
}

app.on("before-quit", () => {
	quitting = true;
	stopStatusPolling();
	killRelayChild();
});

app.on("window-all-closed", (event) => {
	if (store.get("allowInBackground") === true && !quitting) {
		event.preventDefault();
		return;
	}
	if (process.platform !== "darwin") {
		app.quit();
	}
});

ipcMain.handle("get-status", async () => pushStatus());
ipcMain.handle("enable-sync", async () => enableSync());
ipcMain.handle("disconnect-sync", async () => disconnectSync());
ipcMain.handle("set-prefs", async (_event, prefs) => {
	if (typeof prefs.enableOnStartup === "boolean") {
		store.set("enableOnStartup", prefs.enableOnStartup);
	}
	if (typeof prefs.allowInBackground === "boolean") {
		store.set("allowInBackground", prefs.allowInBackground);
	}
	if (typeof prefs.enableMcp === "boolean") {
		setMcpEnabled(prefs.enableMcp);
	}
	applyStartupSettings();
	return pushStatus();
});
ipcMain.handle("open-external", async (_event, url) => {
	if (typeof url === "string" && url.startsWith("http")) {
		await shell.openExternal(url);
	}
});
