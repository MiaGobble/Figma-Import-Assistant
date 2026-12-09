const fs = require("fs");
const path = require("path");
const https = require("https");
const { spawnSync } = require("child_process");

// Windows without Developer Mode fails extracting darwin symlinks from
// electron-builder's winCodeSign archive. Pre-extract and stub those files.
if (process.platform !== "win32") {
	process.exit(0);
}

const VERSION = "2.6.0";
const DOWNLOAD_URL =
	`https://github.com/electron-userland/electron-builder-binaries/releases/download/winCodeSign-${VERSION}/winCodeSign-${VERSION}.7z`;

const cacheRoot = path.join(process.env.LOCALAPPDATA || "", "electron-builder", "Cache", "winCodeSign");
const seven = path.join(__dirname, "..", "node_modules", "7zip-bin", "win", "x64", "7za.exe");
const outDir = path.join(cacheRoot, `winCodeSign-${VERSION}`);
const archivePath = path.join(cacheRoot, `winCodeSign-${VERSION}.7z`);

function ensureStubs() {
	const stubs = [
		path.join(outDir, "darwin", "10.12", "lib", "libcrypto.dylib"),
		path.join(outDir, "darwin", "10.12", "lib", "libssl.dylib"),
	];
	for (const stub of stubs) {
		fs.mkdirSync(path.dirname(stub), { recursive: true });
		if (!fs.existsSync(stub)) {
			fs.writeFileSync(stub, "");
		}
	}
}

function download(url, dest) {
	return new Promise((resolve, reject) => {
		const file = fs.createWriteStream(dest);
		const get = (currentUrl) => {
			https
				.get(currentUrl, (res) => {
					if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location) {
						res.resume();
						get(res.headers.location);
						return;
					}
					if (res.statusCode !== 200) {
						reject(new Error(`Download failed: HTTP ${res.statusCode}`));
						res.resume();
						return;
					}
					res.pipe(file);
					file.on("finish", () => file.close(() => resolve()));
				})
				.on("error", reject);
		};
		get(url);
	});
}

async function main() {
	if (fs.existsSync(path.join(outDir, "rcedit-x64.exe"))) {
		ensureStubs();
		return;
	}

	if (!fs.existsSync(seven)) {
		console.warn("7za.exe missing; skipping winCodeSign prep");
		return;
	}

	fs.mkdirSync(cacheRoot, { recursive: true });

	if (!fs.existsSync(archivePath)) {
		console.log(`Downloading winCodeSign ${VERSION}…`);
		await download(DOWNLOAD_URL, archivePath);
	}

	spawnSync(seven, ["x", "-bd", "-y", archivePath, `-o${outDir}`], { stdio: "ignore" });
	ensureStubs();

	if (!fs.existsSync(path.join(outDir, "rcedit-x64.exe"))) {
		console.warn("winCodeSign prep incomplete; electron-builder may still fail on symlink extract");
		return;
	}

	console.log(`Prepared winCodeSign cache at ${outDir}`);
}

main().catch((error) => {
	console.warn(String(error && error.message ? error.message : error));
	process.exit(0);
});
