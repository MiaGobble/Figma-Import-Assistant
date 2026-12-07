# Using the Plugin

Open the Roblox plugin to the **home** view: **Connect to Sync** for live Figma sync (see [Sync mode](./sync.md)), or **Open Editor** for the manual / opportunistic tools.

In the editor, select a `ScreenGui` (or any `GuiObject` under one). Properties, settings, and clipboard auto import all work on that selection. Auto import settings still live on the owning `ScreenGui`. Sync imports create a new `ScreenGui` for you.

In Figma, put the UI you care about inside a parent frame that matches your target viewport. A 1920x1080 frame is the usual 16:9 setup, and it matches the plugin's default parent size when no Figma size is stored yet.

::: warning
Exports that are not wrapped in a clear parent frame are harder to scale and position. Prefer a 1920x1080 (or other fixed) parent frame for the smoothest workflow.
:::

## Figma Properties

![](/figma-properties.png)

These are Figma-like properties you can set for UI elements. With an element selected, you can change:

- X Position
- Y Position
- Width
- Height
- Stroke Thickness
- Shadow X Offset
- Shadow Y Offset
- Shadow Spread
- Shadow Radius

There are also Roblox-related fields:

- Image Id
- Anchor Point X
- Anchor Point Y
- Name
- Rotation

Click **Apply Changes** at the bottom of the plugin to write them.

## Settings

![](/settings.png)

Per-instance toggles:

- **Aspect Ratio Constraint**: Keep the Figma aspect ratio on the instance
- **Clip Descendants**: Clip children to the instance bounds
- **UI Shadows**: Prefer native `UIShadow` for drop shadows (same toggle used by Auto Import)

Select an instance, set the toggles, then click **Apply Changes**.

## Instance Building

![](/instance-building.png)

Quick-create buttons for:

- ImageLabel, ImageButton
- TextLabel, TextButton, TextBox
- Frame, ScrollingFrame
- UICorner, UIStroke

## Convert Selected

![](/convert-selected.png)

Convert the selection to another class while keeping what can be copied across:

- To ImageLabel / ImageButton
- To Frame / ScrollingFrame
- To TextLabel / TextButton / TextBox

Example: select an `ImageLabel`, click **To ImageButton**.

## Image Mapping

![](/image-mapping.png)

Bulk-apply image IDs after import. See [Image Mapping](./image-mapping.md).

## Auto Import

![](/auto-import.png)

Paste Figma export JSON and generate the tree. See [Auto Importing](./auto-importing.md) for settings, tags, shadows, gradients, and the full workflow.
