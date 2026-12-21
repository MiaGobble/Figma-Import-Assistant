# Import Settings

These toggles control how the next Sync or clipboard import builds instances.

**Where to edit them**
- Studio home → **Sync Settings** (primary for Sync; pushed to Figma while paired)
- Studio editor → **Opportunistic Import** (same list; written onto the owning `ScreenGui` on **Import Now**)

When Sync accepts an import, Studio creates a new `ScreenGui` under `StarterGui` and stamps these settings onto it before building the tree. Creator reads those `FigmaSetting_*` attributes during import.

| Setting | Default | What it does |
| --- | --- | --- |
| Infer Aspect Ratio | On | Adds aspect-ratio constraints from Figma size |
| Default Middle Anchor | On | Uses `0.5, 0.5` anchors (helps rotated / centered layouts) |
| Top-Level Constraints | On | Aspect ratio and middle anchor apply only to the import root, not children |
| Infer Frames | On | FRAME / GROUP nodes become `Frame` instead of `ImageLabel` |
| Infer Text | On | TEXT nodes become `TextLabel` |
| Scale Text | On | Sets `TextScaled` and vertical padding so text keeps its Figma size as the UI resizes |
| Infer Opacity | On | Applies Figma fill / layer opacity |
| Infer Strokes | On | Creates `UIStroke` from visible Figma strokes |
| Infer Color | On | Applies solid fill color as `BackgroundColor3` |
| Infer Layout | On | Builds `UIListLayout` + padding from Figma auto layout |
| Infer Corners | On | Creates `UICorner` (uniform or per-corner) |
| Clip Frames | On | Clips the frames that have **Clip content** on in Figma. Scrolling frames always clip |
| Rounded As CanvasGroup | On | Upgrades rounded frames to `CanvasGroup` (still runs when shadowed) |
| UI Shadows | On | Maps Figma drop shadows and inner shadows to native `UIShadow` |
| Infer Gradients | On | Maps gradient fills to `UIGradient` |
| Auto-approve sync requests | Off | Accepts Sync imports immediately (skips the 15s Accept queue) |

Without tags and with Infer Frames / Infer Text off, nodes default to `ImageLabel`. Turn inference on or use [tags](./tags.md) for Frames and TextLabels.

The editor’s separate **Settings** section (Aspect Ratio / Clip Descendants / UI Shadows) is per selected instance when you click **Apply Changes**. It is not the same as this list. See [Using the Editor](./using-the-editor.md).

## Clipping inside images

An image includes its own stroke and shadow, so it cannot clip its children without letting them cover its border. When an image layer has **Clip content** on in Figma:

- A child that spills out goes inside a `CanvasGroup` named `FigmaClipGroup`, which has the size and corners of the Figma layer
- A child that sits flush in a rounded corner gets that corner's radius

Add `@NO_CLIP` to the image layer to skip both.

## Scrolling frames

`CanvasSize` fits the children of a `@TYPE_SCROLLING_FRAME` layer, in the directions set under **Overflow** in Figma's prototype panel. With no overflow set, it scrolls vertically. If the children already fit, the canvas is zero and nothing scrolls, so set your own `CanvasSize` if you add more at runtime.

## Vector shapes

Figma geometry nodes (`VECTOR`, `BOOLEAN_OPERATION`, `STAR`, `LINE`, `POLYGON`, `ELLIPSE`, `RECTANGLE`) always import as `ImageLabel` rasters. Export/import normalize position and rotation onto a clean `relativeTransform` (x/y/rotation kept in sync). Import always uses middle anchor (`0.5, 0.5`) for those nodes, even when **Default Middle Anchor** is off or **Top-Level Constraints** would skip children.
