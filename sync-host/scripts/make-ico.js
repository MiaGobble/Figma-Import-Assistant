const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

// Minimal PNG→ICO writer without native deps (embeds PNG frames).
const pngPath = path.join(__dirname, "..", "assets", "icon.png");
const icoPath = path.join(__dirname, "..", "assets", "icon.ico");
const png = fs.readFileSync(pngPath);

// Single-image ICO containing the PNG (Vista+). Good enough for installers.
const header = Buffer.alloc(6);
header.writeUInt16LE(0, 0);
header.writeUInt16LE(1, 2);
header.writeUInt16LE(1, 4);

const entry = Buffer.alloc(16);
entry[0] = 0; // 256
entry[1] = 0;
entry[2] = 0;
entry[3] = 0;
entry.writeUInt16LE(1, 4);
entry.writeUInt16LE(32, 6);
entry.writeUInt32LE(png.length, 8);
entry.writeUInt32LE(6 + 16, 12);

fs.writeFileSync(icoPath, Buffer.concat([header, entry, png]));
console.log(`Wrote ${icoPath} (${fs.statSync(icoPath).size} bytes)`);
