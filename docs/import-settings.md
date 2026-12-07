# Import Settings

These live on the owning `ScreenGui` and apply to the next Sync or clipboard import. Defaults match the usual Figma look. Sync pushes them to Figma while paired.

| Setting | Default | What it does |
| --- | --- | --- |
| Infer Aspect Ratio | On | Adds aspect-ratio constraints from Figma size |
| Default Middle Anchor | On | Uses `0.5, 0.5` anchors (helps rotated / centered layouts) |
| Top-Level Constraints | On | Aspect ratio and middle anchor apply only to the import root, not children |
| Infer Frames | On | FRAME / GROUP nodes become `Frame` instead of `ImageLabel` |
| Infer Text | On | TEXT nodes become `TextLabel` |
| Scale Text | On | Sets `TextScaled` and vertical padding so text fits the box |
| Infer Opacity | On | Applies Figma fill / layer opacity |
| Infer Strokes | On | Creates `UIStroke` from visible Figma strokes |
| Infer Color | On | Applies solid fill color as `BackgroundColor3` |
| Infer Layout | On | Builds `UIListLayout` + padding from Figma auto layout |
| Infer Corners | On | Creates `UICorner` (uniform or per-corner) |
| Clip Frames | On | Sets `ClipsDescendants` from Figma clip / rounded hosts |
| Rounded As CanvasGroup | On | Upgrades rounded frames to `CanvasGroup` (still runs when shadowed) |
| UI Shadows | On | Maps Figma drop shadows to native `UIShadow` |
| Infer Gradients | On | Maps gradient fills to `UIGradient` |
| Auto-approve sync requests | Off | Accepts Sync imports immediately (skips the 15s Accept queue) |

Without tags and with Infer Frames / Infer Text off, nodes default to `ImageLabel`. Turn inference on or use [tags](./tags.md) for Frames and TextLabels.

## Vector shapes

Figma geometry nodes (`VECTOR`, `BOOLEAN_OPERATION`, `STAR`, `LINE`, `POLYGON`, `ELLIPSE`, `RECTANGLE`) always import as `ImageLabel` rasters. Export/import normalize position and rotation onto a clean `relativeTransform` (x/y/rotation kept in sync). Import always uses middle anchor (`0.5, 0.5`) for those nodes, even when **Default Middle Anchor** is off or **Top-Level Constraints** would skip children.
