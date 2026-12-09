process.env.CSC_IDENTITY_AUTO_DISCOVERY = "false";
const { spawnSync } = require("child_process");
const path = require("path");

const electronBuilder = path.join(
	__dirname,
	"..",
	"node_modules",
	"electron-builder",
	"cli.js"
);
const result = spawnSync(process.execPath, [electronBuilder, ...process.argv.slice(2)], {
	stdio: "inherit",
	env: process.env,
	cwd: path.join(__dirname, ".."),
});
process.exit(result.status == null ? 1 : result.status);
