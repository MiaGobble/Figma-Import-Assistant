import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/streamableHttp.js";
import { z } from "zod";

const QUICK_TIMEOUT_MS = 15000;
const IMPORT_TIMEOUT_MS = 10 * 60 * 1000;

const INSTRUCTIONS = `Figma Importer Assistant imports UI from Figma into Roblox Studio.
Sync Host must be running, and both the Figma plugin and the Roblox Studio plugin must be open.

Typical workflow:
1. get_status to confirm Figma and Studio are connected.
2. preview_import on a screen frame to see every layer's tags and the Roblox class it will import as.
3. set_tags to change classes or skip layers. list_tags explains each tag.
4. import_to_studio with the layers to import.
5. The user accepts the import in Studio, unless they turned on auto-approve.

Rules that keep imports clean:
- Layers passed to import_to_studio must share one parent FRAME. That frame's size becomes the ScreenGui's reference size (usually 1920x1080). Import the children of a screen frame, never the top-level screen frame itself.
- Tags live in layer names after "@" (for example "Play@TYPE_BUTTON"). Use set_tags instead of renaming layers by hand.
- Image classes (ImageLabel / ImageButton) are uploaded to Roblox as PNGs. Prefer real Frames and TextLabels for anything that should stay editable in Studio.`;

function toTextResult(value) {
	return {
		content: [{ type: "text", text: JSON.stringify(value, null, 2) }],
	};
}

async function runTool(work) {
	try {
		return toTextResult(await work());
	} catch (error) {
		return {
			isError: true,
			content: [{ type: "text", text: error instanceof Error ? error.message : String(error) }],
		};
	}
}

function buildServer(bridge, getPairState) {
	const server = new McpServer(
		{ name: "figma-import-assistant", version: "1.0.0" },
		{ instructions: INSTRUCTIONS }
	);

	server.registerTool(
		"get_status",
		{
			title: "Get sync status",
			description: "Whether the Figma plugin and Roblox Studio are connected to Sync Host and paired.",
			annotations: { readOnlyHint: true },
		},
		() => runTool(async () => getPairState())
	);

	server.registerTool(
		"list_tags",
		{
			title: "List tags",
			description: "Every layer-name tag the importer understands and what it does.",
			annotations: { readOnlyHint: true },
		},
		() => runTool(() => bridge.request("figma", "listTags", {}, QUICK_TIMEOUT_MS))
	);

	server.registerTool(
		"preview_import",
		{
			title: "Preview import",
			description:
				"Read a Figma layer tree with each layer's tags and the Roblox class it will import as, using Studio's current import settings. Also reports the parent frame and anything that would block an import.",
			inputSchema: {
				nodeId: z
					.string()
					.optional()
					.describe('Figma node id, such as "12:34". Defaults to the current Figma selection.'),
			},
			annotations: { readOnlyHint: true },
		},
		({ nodeId }) => runTool(() => bridge.request("figma", "previewImport", { nodeId }, QUICK_TIMEOUT_MS))
	);

	server.registerTool(
		"set_tags",
		{
			title: "Set tags",
			description: "Add or remove tags on Figma layers. Returns each layer's new name.",
			inputSchema: {
				nodeIds: z.array(z.string()).min(1).describe("Figma node ids to change."),
				add: z.array(z.string()).optional().describe('Tags to add, without "@" (see list_tags).'),
				remove: z.array(z.string()).optional().describe('Tags to remove, without "@".'),
			},
		},
		({ nodeIds, add, remove }) =>
			runTool(() => bridge.request("figma", "setTags", { nodeIds, add, remove }, QUICK_TIMEOUT_MS))
	);

	server.registerTool(
		"import_to_studio",
		{
			title: "Import to Studio",
			description:
				"Export Figma layers with Sync (uploading image layers to Roblox) and send them to Studio as a new ScreenGui. Waits for the user to accept or decline in Studio and returns the outcome. The layers must share one parent frame.",
			inputSchema: {
				nodeIds: z.array(z.string()).min(1).describe("Figma node ids to import. They must share one parent frame."),
			},
			annotations: { openWorldHint: true },
		},
		({ nodeIds }) => runTool(() => bridge.request("figma", "importToStudio", { nodeIds }, IMPORT_TIMEOUT_MS))
	);

	server.registerTool(
		"get_import_settings",
		{
			title: "Get import settings",
			description: "Studio's Sync import settings: each key, its current value, and what it does.",
			annotations: { readOnlyHint: true },
		},
		() => runTool(() => bridge.request("studio", "getSettings", {}, QUICK_TIMEOUT_MS))
	);

	server.registerTool(
		"set_import_settings",
		{
			title: "Set import settings",
			description:
				"Change Studio's Sync import settings for the next import. Keys come from get_import_settings. Shows up in the Studio plugin like a manual change. AutoApproveSyncRequests is read-only here: only the user can change it, in Studio.",
			inputSchema: {
				settings: z.record(z.string(), z.boolean()).describe("Setting keys mapped to their new values."),
			},
		},
		({ settings }) => runTool(() => bridge.request("studio", "setSettings", { settings }, QUICK_TIMEOUT_MS))
	);

	return server;
}

export function createMcpHandler(bridge, getPairState) {
	return async function handleMcpRequest(req, res, body) {
		// Stateless: a fresh server and transport per request.
		const server = buildServer(bridge, getPairState);
		const transport = new StreamableHTTPServerTransport({
			sessionIdGenerator: undefined,
			enableJsonResponse: true,
		});

		res.on("close", () => {
			transport.close();
			server.close();
		});

		await server.connect(transport);
		await transport.handleRequest(req, res, body);
	};
}
