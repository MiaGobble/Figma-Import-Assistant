---
name: figma-import-assistant
description: Import Figma UI into Roblox Studio with the Figma Importer Assistant MCP server (Sync Host). Use when the user wants to tag Figma layers for Roblox, preview what a Figma frame becomes in Studio, or send Figma UI into Studio as a ScreenGui.
---

# Figma Importer Assistant

Figma Importer Assistant turns Figma layers into Roblox GUI instances. Its MCP server runs inside Sync Host at `http://localhost:3847/mcp`. Tags in layer names decide what each layer becomes, and the user approves every import in Studio.

## Before you start

Call `get_status`. Figma and Studio must both be connected. If either is missing, tell the user what to open and stop:

- Figma missing: open the Figma Importer Assistant plugin in their Figma file.
- Studio missing: open Studio with the plugin installed. Only one Studio window can hold Sync.
- Nothing answers at all: open Sync Host and click **Enable Sync**.
- 403 or "MCP is off": check **Allow AI agents (MCP)** in Sync Host. It is off by default, and only the user can turn it on.

## Workflow

1. **Find the screen frame.** UI should sit inside a fixed-size parent frame, usually 1920x1080. If you have the Figma MCP server, use it to read the design and get node ids. Otherwise use the user's current selection.
2. **Preview.** `preview_import` with the screen frame's id. It returns every layer with its tags, `importsAs` (the Roblox class), and notes for skipped or grouped layers. It reads Studio's current import settings, so the classes are what the import will really produce.
3. **Tag.** Fix anything that imports as the wrong class with `set_tags`. Batch layers that need the same change into one call.
4. **Preview again** to confirm. Previews are free; imports upload images and need the user.
5. **Import.** `import_to_studio` with the ids of the layers *inside* the screen frame. Never pass the screen frame itself: its size becomes the ScreenGui's reference size, so it must be the shared parent.
6. **Report the outcome.** The tool waits for Studio. `accepted` means a new ScreenGui is under StarterGui. `declined` or `expired` means nothing was created; ask before trying again.

## Rules for `import_to_studio`

- Every layer must share one parent FRAME. Layers from different frames fail.
- The user has to click **Accept** in Studio within 15 seconds unless they turned on auto-approve. Tell them to watch Studio before you call it.
- Image layers upload to Roblox through the user's Open Cloud key. Don't import the same screen over and over to experiment; preview instead.

## Choosing tags

Tags go after `@` in the layer name (`Play@TYPE_BUTTON`). Always change them with `set_tags`, passing names without `@`. `list_tags` has the full list.

| Want | Tag | When |
| --- | --- | --- |
| Clickable button | `TYPE_BUTTON` | Anything the player presses. Imports as an ImageButton. |
| Plain container | `TYPE_FRAME` | Backgrounds, panels, layout wrappers that would otherwise rasterize. |
| Scrolling list | `TYPE_SCROLLING_FRAME` | Lists and grids taller or wider than their box. |
| Real text | `TEXT` | Text that would otherwise become an image (for example, text inside a component). |
| Flat image | `TYPE_IMAGE` | Icons, illustrations, and decorative art. |
| One image for a whole group | `GROUP` | Complex art made of many shapes. Children are not exported. |
| Skip entirely | `IGNORE` | Guides, notes, hidden variants, design-only overlays. |
| Paint into parent image only | `TEXTURE` | Details that belong in a parent's baked image but shouldn't be their own instance. |
| Separate from a baked parent | `INDEPENDENT` | A child that must stay its own instance when its parent exports as an image. |
| Keep aspect ratio | `FIT` | Image layers that must not stretch. |
| Let children overflow | `NO_CLIP` | Frames whose children intentionally spill outside (badges, glows). |

Prefer Frames and TextLabels over images. They stay editable in Studio, scale cleanly, and cost no uploads. Use images for icons and art, not for rectangles and text.

Tags beat inference. Without a type tag, vector shapes (VECTOR, BOOLEAN_OPERATION, STAR, LINE, POLYGON, ELLIPSE, RECTANGLE) import as images, and frames and text follow the Infer Frames and Infer Text settings. Check `importsAs` in the preview instead of guessing.

## Import settings

`get_import_settings` lists each setting with its value and description. Change them with `set_import_settings` only when the user asks or when a setting clearly blocks what they want (for example, Infer Text off while they want TextLabels). Changes show up in the Studio plugin and stick for later imports, so mention what you changed. You can't change `AutoApproveSyncRequests`. That one belongs to the user.

## Errors

| Error | Meaning |
| --- | --- |
| "is not connected to Sync Host" | That plugin is closed. Ask the user to open it. |
| "did not answer within" | The plugin is busy or frozen. Ask the user to check it. |
| "No Open Cloud key saved" | The user needs to add a key with **Edit Open Cloud key** in the Figma plugin. |
| "A Sync export is already running" | Wait for the current export, then retry. |
| `importBlocker` in a preview | The layers can't import together. Usually you passed the screen frame or layers from different frames. |
