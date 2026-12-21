# Using with AI

Sync Host has an MCP server built in, so an AI agent (Claude Code, Cursor, VS Code, or anything else that speaks MCP) can tag your Figma layers and import them into Studio for you. You still approve every import in Studio, same as when you click the button yourself, unless you turned on auto-approve.

It's useful for the tedious part: going through a big screen, marking which layers should be buttons, text, or skipped, and checking what each one will turn into before anything gets uploaded.

## What you need

Everything from [How to Import](./how-to-import.md) still applies:

- Sync Host is running with Sync enabled, and **Allow AI agents (MCP)** is checked
- The Figma plugin is open in your file
- Studio is open with the plugin installed
- An Open Cloud key is saved in the Figma plugin (for image uploads)

AI access is off until you check that box, and you can uncheck it any time without disconnecting Figma or Studio. The MCP server lives at `http://localhost:3847/mcp` and only answers requests from your own machine.

## Connect your agent

**Claude Code**

```sh
claude mcp add --transport http figma-import http://localhost:3847/mcp
```

**Cursor** (`.cursor/mcp.json`)

```json
{
  "mcpServers": {
    "figma-import": { "url": "http://localhost:3847/mcp" }
  }
}
```

**VS Code** (`.vscode/mcp.json`)

```json
{
  "servers": {
    "figma-import": { "type": "http", "url": "http://localhost:3847/mcp" }
  }
}
```

Other clients work the same way: add an HTTP (Streamable HTTP) server pointing at that URL.

## What the agent can do

| Tool | What it does |
| --- | --- |
| `get_status` | Checks that Figma and Studio are connected |
| `list_tags` | Lists every [tag](./tags.md) and what it does |
| `preview_import` | Shows a layer tree with each layer's tags and the Roblox class it will become |
| `set_tags` | Adds or removes tags on layers |
| `import_to_studio` | Exports layers through Sync and waits for you to accept or decline in Studio |
| `get_import_settings` | Reads the [Import Settings](./import-settings.md) from Studio |
| `set_import_settings` | Changes those settings, the same as flipping the toggles yourself. Auto-approve is the exception: only you can change that one |

`preview_import` is the one to lean on. It answers "what will this turn into?" without uploading anything, so the agent can fix tags before you spend an import on it.

## Give it a try

Select a screen frame in Figma and ask something like:

> Preview the import for my selected frame. Make the buttons ImageButtons, skip the guide layers, then import everything inside the frame into Studio.

The agent previews the frame, tags the layers, and sends the import. Studio queues it for **Accept** like any other Sync import, and the agent finds out whether you accepted, declined, or let it time out.

::: tip
Import the layers *inside* your screen frame, not the frame itself. The frame's size becomes the `ScreenGui`'s reference size. The agent is told this, but it's worth knowing when you ask for something specific.
:::

## Teach your agent the rules

The MCP server hands the basics to the agent when it connects. For better tagging, give it the [Figma Importer skill](https://github.com/MiaGobble/Figma-Import-Assistant/blob/main/skills/figma-import-assistant/SKILL.md). It covers which tags to reach for, how to lay out a screen, and what common errors mean.

For Claude Code, copy the `skills/figma-import-assistant` folder into `~/.claude/skills/`. Other agents can read the file as plain instructions.

It pairs well with the official [Figma MCP server](https://help.figma.com/hc/en-us/articles/32132100833559) for reading designs, and the Roblox Studio MCP for checking the result after the import lands.

Docs for agents are also at [/llms.txt](https://figma-importer.igottic.com/llms.txt).

## If something goes wrong

The agent sees the same errors you would, in plain text. The common ones:

- **"The Figma plugin is not connected to Sync Host."** Open the Figma plugin in your file.
- **"Roblox Studio is not connected to Sync Host."** Open Studio, or close the other Studio window that's holding Sync.
- **"No Open Cloud key saved."** Add one with **Edit Open Cloud key** in the Figma plugin.
- **"A Sync export is already running in Figma."** Wait for the current export to finish.
- **"MCP is off."** Check **Allow AI agents (MCP)** in Sync Host. Some agents only show this as a failed connection or a 403.

Nothing at `localhost:3847/mcp` at all? Check that Sync Host is open and Sync is enabled. See [Common Issues](./common-issues.md) for the rest.
