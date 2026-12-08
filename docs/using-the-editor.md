# Using the Editor

From the Studio plugin home view, click **Open Editor**. Properties, per-instance settings, instance creation, class conversion, image mapping, and opportunistic (clipboard) import live here.

Sync is [How to Import](./how-to-import.md). On the home view, **Connect to Sync** / **Disconnect from Sync** pairs with Figma while Sync Host is enabled.

Select a `ScreenGui` (or any `GuiObject` under one). Properties, settings, and opportunistic import use that selection. Import settings live on the owning `ScreenGui`.

In Figma, **Open Opportunistic View** is the clipboard JSON and tag tools. Walkthrough: [Clipboard Import](./clipboard-import.md).

## Figma Properties

![](/figma-properties.png)

With an element selected:

- X Position, Y Position, Width, Height
- Stroke Thickness
- Shadow X Offset, Y Offset, Spread, Radius
- Image Id, Anchor Point X / Y, Name, Rotation

**Apply Changes** writes them.

## Settings

![](/settings.png)

- **Aspect Ratio Constraint**: keep the Figma aspect ratio
- **Clip Descendants**: clip children to the instance bounds
- **UI Shadows**: prefer native `UIShadow` (same toggle as import settings)

Select an instance, set the toggles, **Apply Changes**.

## Instance Building

![](/instance-building.png)

Quick-create: ImageLabel, ImageButton, TextLabel, TextButton, TextBox, Frame, ScrollingFrame, UICorner, UIStroke.

## Convert Selected

![](/convert-selected.png)

Convert the selection while keeping what can copy across: ImageLabel / ImageButton, Frame / CanvasGroup / ScrollingFrame, TextLabel / TextButton / TextBox.

## Image Mapping

![](/image-mapping.png)

Click **Open Image Mapping** to open the mapping page in the same plugin window. Sync already sets ids from Open Cloud; use this after clipboard imports or to swap assets. [Image Mapping](./image-mapping.md).

## Opportunistic Import

![](/auto-import.png)

Paste Figma export JSON and click **Import Now**. Prefer a fixed parent frame (1920x1080 for 16:9). See [Clipboard Import](./clipboard-import.md), [Import Settings](./import-settings.md), and [Tags](./tags.md).
