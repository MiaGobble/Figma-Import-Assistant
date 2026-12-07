# Using the Editor

From the Studio plugin home view, click **Open Editor**. This is the manual toolbox: Figma-like properties, per-instance settings, quick instance creation, class conversion, image mapping, and clipboard auto import.

Live Sync import over Sync Host is [How to Import](./how-to-import.md).

Select a `ScreenGui` (or any `GuiObject` under one). Properties, settings, and clipboard auto import all work on that selection. Auto import settings live on the owning `ScreenGui`.

In Figma, **Open Opportunistic View** keeps the clipboard JSON and tag tools. That view does not use Sync Host or Open Cloud. The export walkthrough is [Auto Importing](./auto-importing.md).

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

Paste Figma export JSON and generate the tree. Wrap that export in a fixed parent frame first (1920x1080 is the usual 16:9 size). See [Auto Importing](./auto-importing.md) for settings, tags, shadows, gradients, and the full workflow.
