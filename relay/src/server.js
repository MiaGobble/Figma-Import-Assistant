import { createServer } from "node:http";
import { WebSocketServer } from "ws";
import { createBridge } from "./bridge.js";
import { createMcpHandler } from "./mcp.js";

const DEFAULT_PORT = 3847;
const PORT = Number(process.env.FIGMA_SYNC_PORT || process.argv[2] || DEFAULT_PORT);
const LOCAL_HOSTS = new Set([`localhost:${PORT}`, `127.0.0.1:${PORT}`, `[::1]:${PORT}`]);

// Browsers always send Origin and pages cannot hide it. Studio sends none.
// Figma runs plugin windows in an iframe whose origin is "null".
const FIGMA_ORIGINS = new Set(["null", "https://www.figma.com"]);

// Off unless Sync Host turns it on, at launch or through setMcpEnabled.
let isMcpEnabled = process.env.FIGMA_SYNC_MCP === "1";

/** @type {Map<"figma" | "studio", import("ws").WebSocket>} */
const clients = new Map();

function send(socket, message) {
	if (!socket || socket.readyState !== socket.OPEN) {
		return;
	}

	socket.send(JSON.stringify(message));
}

function isLive(socket) {
	return Boolean(socket && socket.readyState === socket.OPEN);
}

function getPairState() {
	const figma = clients.get("figma");
	const studio = clients.get("studio");
	const figmaLive = isLive(figma);
	const studioLive = isLive(studio);

	if (figma && !figmaLive) {
		clients.delete("figma");
	}

	if (studio && !studioLive) {
		clients.delete("studio");
	}

	return {
		paired: figmaLive && studioLive,
		roles: {
			figma: figmaLive,
			studio: studioLive,
		},
	};
}

function isAllowedOrigin(role, origin) {
	return !origin || (role === "figma" && FIGMA_ORIGINS.has(origin));
}

function getLiveClient(role) {
	const socket = clients.get(role);
	return isLive(socket) ? socket : null;
}

const bridge = createBridge(getLiveClient, send);
const handleMcpRequest = createMcpHandler(bridge, getPairState);

function broadcastPairState() {
	const state = getPairState();
	const payload = {
		type: "paired",
		payload: state,
	};

	send(clients.get("figma"), payload);
	send(clients.get("studio"), payload);
}

function forward(fromRole, message) {
	const targetRole = fromRole === "figma" ? "studio" : "figma";
	const target = clients.get(targetRole);

	if (!target) {
		const source = clients.get(fromRole);
		send(source, {
			type: "error",
			payload: {
				message: `No ${targetRole} client connected.`,
			},
		});
		return;
	}

	send(target, message);
}

function detachSocket(socket) {
	for (const [role, client] of clients.entries()) {
		if (client === socket) {
			clients.delete(role);
			bridge.rejectRole(role);
			broadcastPairState();
			console.log(`[relay] ${role} disconnected`);
			return;
		}
	}
}

function attachSocket(socket, req) {
	const origin = req.headers.origin;

	socket.on("message", (raw) => {
		let message;

		try {
			message = JSON.parse(String(raw));
		} catch (_) {
			send(socket, {
				type: "error",
				payload: { message: "Invalid JSON frame." },
			});
			return;
		}

		if (!message || typeof message.type !== "string") {
			send(socket, {
				type: "error",
				payload: { message: "Message requires a string type." },
			});
			return;
		}

		if (message.type === "hello") {
			const role = message.payload && message.payload.role;

			if (role !== "figma" && role !== "studio") {
				send(socket, {
					type: "error",
					payload: { message: 'hello.payload.role must be "figma" or "studio".' },
				});
				return;
			}

			if (!isAllowedOrigin(role, origin)) {
				console.warn(`[relay] refused ${role} connection from origin ${origin}`);
				socket.close(4003, "Origin not allowed");
				return;
			}

			const existing = clients.get(role);

			// First client of a role keeps it; later ones retry until it leaves.
			if (existing && existing !== socket && isLive(existing)) {
				send(socket, {
					type: "roleTaken",
					payload: { role },
				});
				socket.close(4001, `${role} already connected`);
				return;
			}

			clients.set(role, socket);
			console.log(`[relay] ${role} connected`);
			send(socket, {
				type: "hello",
				payload: { ok: true, role },
			});
			broadcastPairState();
			return;
		}

		if (message.type === "ping") {
			send(socket, {
				type: "pong",
				requestId: message.requestId,
				payload: getPairState(),
			});
			return;
		}

		let fromRole = null;

		for (const [role, client] of clients.entries()) {
			if (client === socket) {
				fromRole = role;
				break;
			}
		}

		if (!fromRole) {
			send(socket, {
				type: "error",
				payload: { message: "Send hello with role before other messages." },
			});
			return;
		}

		if (message.type === "agentResult") {
			bridge.handleResult(fromRole, message);
			return;
		}

		// Only the relay's own MCP server may send commands to a plugin.
		if (message.type === "agentCommand") {
			console.warn(`[relay] dropped agentCommand from ${fromRole}`);
			return;
		}

		forward(fromRole, message);
	});

	socket.on("close", () => {
		detachSocket(socket);
	});

	socket.on("error", (err) => {
		console.error("[relay] socket error", err.message);
		detachSocket(socket);
	});
}

function setCors(res) {
	res.setHeader("Access-Control-Allow-Origin", "*");
	res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
	res.setHeader(
		"Access-Control-Allow-Headers",
		"Content-Type, x-api-key, x-user-id, x-display-name"
	);
}

function readBody(req) {
	return new Promise((resolve, reject) => {
		const chunks = [];
		req.on("data", (chunk) => {
			chunks.push(chunk);
		});
		req.on("end", () => {
			resolve(Buffer.concat(chunks));
		});
		req.on("error", reject);
	});
}

function sanitizeDisplayName(name) {
	const cleaned = String(name || "FigmaImport")
		.replace(/[^a-zA-Z0-9 ]+/g, " ")
		.replace(/\s+/g, " ")
		.trim()
		.slice(0, 50);
	return cleaned.length > 0 ? cleaned : "FigmaImport";
}

function sleep(ms) {
	return new Promise((resolve) => setTimeout(resolve, ms));
}

async function pollAssetOperation(apiKey, operationPath) {
	const operationId = String(operationPath || "").replace(/^operations\//, "");
	const url = `https://apis.roblox.com/assets/v1/operations/${operationId}`;

	for (let attempt = 0; attempt < 90; attempt += 1) {
		const response = await fetch(url, {
			method: "GET",
			headers: {
				"x-api-key": apiKey,
			},
		});

		if (!response.ok) {
			const text = await response.text();
			throw new Error(`Open Cloud operation poll failed (${response.status}): ${text}`);
		}

		const body = await response.json();

		if (body.done) {
			if (body.error) {
				throw new Error(body.error.message || "Open Cloud upload failed.");
			}

			const assetId = body.response && (body.response.assetId || body.response.path);
			if (!assetId) {
				throw new Error("Open Cloud upload finished without assetId.");
			}

			return String(assetId).replace(/^assets\//, "");
		}

		await sleep(1000);
	}

	throw new Error("Open Cloud upload timed out.");
}

async function uploadPngToOpenCloud(apiKey, userId, displayName, pngBuffer) {
	const form = new FormData();
	const safeName = `${sanitizeDisplayName(displayName)}.png`;
	const numericUserId = Number(userId);

	form.append(
		"request",
		JSON.stringify({
			assetType: "Image",
			displayName: sanitizeDisplayName(displayName),
			description: "Uploaded by Figma Importer Assistant sync",
			creationContext: {
				creator: {
					userId: Number.isFinite(numericUserId) ? numericUserId : String(userId),
				},
			},
		})
	);
	form.append("fileContent", new Blob([pngBuffer], { type: "image/png" }), safeName);

	const response = await fetch("https://apis.roblox.com/assets/v1/assets", {
		method: "POST",
		headers: {
			"x-api-key": apiKey,
		},
		body: form,
	});

	if (!response.ok) {
		const text = await response.text();
		throw new Error(`Open Cloud upload failed (${response.status}): ${text}`);
	}

	const body = await response.json();
	const operationPath = body.path || body.operationId || (body.operation && body.operation.path);

	if (!operationPath) {
		throw new Error("Open Cloud did not return an operation path.");
	}

	return pollAssetOperation(apiKey, operationPath);
}

// MCP clients are local processes. Browsers always send Origin, so refusing it
// keeps web pages out; checking Host blocks DNS rebinding.
function isLocalAgentRequest(req) {
	return LOCAL_HOSTS.has(req.headers.host) && !req.headers.origin;
}

function sendForbidden(res, error) {
	res.writeHead(403, { "Content-Type": "application/json" });
	res.end(JSON.stringify({ error }));
}

async function handleHttpRequest(req, res) {
	const url = new URL(req.url || "/", `http://${req.headers.host || "localhost"}`);

	if (url.pathname === "/mcp") {
		if (!isLocalAgentRequest(req)) {
			sendForbidden(res, "MCP only accepts local, non-browser requests.");
			return;
		}

		if (!isMcpEnabled) {
			sendForbidden(res, "MCP is off. Turn on Allow AI agents (MCP) in Sync Host.");
			return;
		}

		await handleMcpRequest(req, res);
		return;
	}

	setCors(res);

	if (req.method === "OPTIONS") {
		res.writeHead(204);
		res.end();
		return;
	}

	if (req.method === "GET" && url.pathname === "/health") {
		const state = getPairState();
		res.writeHead(200, { "Content-Type": "application/json" });
		res.end(JSON.stringify({ ok: true, paired: state.paired, roles: state.roles, mcp: isMcpEnabled }));
		return;
	}

	if (req.method === "POST" && url.pathname === "/upload-image") {
		try {
			const apiKey = String(req.headers["x-api-key"] || "");
			const userId = String(req.headers["x-user-id"] || "");
			const displayName = String(req.headers["x-display-name"] || "FigmaImport");

			if (!apiKey || !userId) {
				res.writeHead(400, { "Content-Type": "application/json" });
				res.end(JSON.stringify({ error: "x-api-key and x-user-id headers are required." }));
				return;
			}

			const pngBuffer = await readBody(req);

			if (!pngBuffer || pngBuffer.length === 0) {
				res.writeHead(400, { "Content-Type": "application/json" });
				res.end(JSON.stringify({ error: "PNG body is empty." }));
				return;
			}

			console.log(
				`[relay] uploading image (${pngBuffer.length} bytes) as "${sanitizeDisplayName(displayName)}"`
			);

			const assetId = await uploadPngToOpenCloud(apiKey, userId, displayName, pngBuffer);

			res.writeHead(200, { "Content-Type": "application/json" });
			res.end(JSON.stringify({ assetId }));
			console.log(`[relay] uploaded assetId=${assetId}`);
		} catch (error) {
			const message = error instanceof Error ? error.message : String(error);
			console.error("[relay] upload failed:", message);
			res.writeHead(502, { "Content-Type": "application/json" });
			res.end(JSON.stringify({ error: message }));
		}
		return;
	}

	res.writeHead(404, { "Content-Type": "application/json" });
	res.end(JSON.stringify({ error: "Not found." }));
}

function listen(host) {
	return new Promise((resolve, reject) => {
		const server = createServer((req, res) => {
			handleHttpRequest(req, res).catch((error) => {
				console.error("[relay] http handler error", error);
				if (!res.headersSent) {
					res.writeHead(500, { "Content-Type": "application/json" });
				}
				res.end(JSON.stringify({ error: "Internal relay error." }));
			});
		});
		const wss = new WebSocketServer({ server });

		wss.on("connection", attachSocket);

		server.once("error", reject);
		server.listen(PORT, host, () => {
			console.log(`[relay] listening on ${host}:${PORT}`);
			resolve({ server, wss });
		});
	});
}

// Sync Host flips MCP while running, so the plugins stay connected.
process.on("message", (message) => {
	if (message && message.type === "setMcpEnabled") {
		isMcpEnabled = message.enabled === true;
		console.log(`[relay] MCP ${isMcpEnabled ? "on" : "off"}`);
	}
});

// Without Sync Host there is no off switch, so do not outlive it.
process.on("disconnect", () => process.exit(0));

// Bind IPv4 and IPv6 loopback. Figma/Studio use ws://localhost which may resolve to either.
const hosts = ["127.0.0.1", "::1"];

Promise.all(
	hosts.map((host) =>
		listen(host).catch((err) => {
			console.warn(`[relay] could not bind ${host}:${PORT} (${err.message})`);
			return null;
		})
	)
).then((servers) => {
	const active = servers.filter(Boolean);

	if (active.length === 0) {
		console.error(`[relay] failed to bind any loopback address on port ${PORT}`);
		process.exit(1);
	}

	console.log(`[relay] connect with ws://localhost:${PORT}`);
	console.log(`[relay] Open Cloud proxy: POST http://localhost:${PORT}/upload-image`);
	console.log(`[relay] MCP server: http://localhost:${PORT}/mcp (${isMcpEnabled ? "on" : "off"})`);
	console.log("[relay] waiting for figma + studio hello messages");
});
