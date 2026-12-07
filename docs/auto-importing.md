# Auto Importing

The biggest feature of this plugin is automatic importing from Figma.

::: warning
You will need the Figma plugin for this to work. See [Getting Started](./intro.md) for more info on installation!
:::

Prefer **[How to Import](./how-to-import.md)** when you want Open Cloud image uploads and a Studio accept queue. This page covers the **opportunistic** clipboard JSON path (Figma → Copy JSON → Studio Auto Import).

Your Figma opportunistic view should look like this:

![](/figma-plugin.png)

Auto import builds Roblox UI from the Figma export: frames, text, strokes, auto layout, corners (including per-corner radii), drop shadows as `UIShadow`, gradients as `UIGradient`, fonts, and text alignment. Most of that is controlled by the Auto Import checkboxes in Studio (defaults are on for the sensible path).

## How to Import (clipboard)

1. Apply tags in Figma when you need a specific class or to skip / group nodes (see [Tags](#tags)).
2. Select what you want to export: the full UI, or a child section (sidebar, one panel, etc.).
3. Click **Export Selection**, then **Copy JSON**. You can also clear the export buffer with **Clear**.

![](/selected-frame.png)

4. In Roblox Studio, select the parent that should receive those nodes:
   - a `ScreenGui` for a full import, or
   - a child `GuiObject` under that `ScreenGui` when you only exported a subtree from Figma
5. Paste the JSON into the Auto Import box and click **Auto Import**. Settings are stored as attributes on the owning `ScreenGui`.

::: tip
Paste accepts plain JSON or JSON wrapped in a markdown code fence. Invisible layers still export (their `visible` flag is stored). `@IGNORE` and `@TEXTURE` drop a node from the tree.
:::

**You still upload images yourself.** Apply them through:

- Property input (not recommended)
- Image mapping (recommended)

See [Image Mapping](./image-mapping.md).

## Auto Import Settings

These live on the owning `ScreenGui` and apply to the next import. Defaults match the usual “make it look like Figma” workflow.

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

Without tags and with Infer Frames / Infer Text off, nodes default to `ImageLabel`. Turn inference on (or tag) when you want Frames and TextLabels.

### Vector shapes

Figma geometry nodes (`VECTOR`, `BOOLEAN_OPERATION`, `STAR`, `LINE`, `POLYGON`, `ELLIPSE`, `RECTANGLE`) always import as `ImageLabel` rasters. Export/import normalize position and rotation onto a clean `relativeTransform` (x/y/rotation kept in sync). Import always uses middle anchor (`0.5, 0.5`) for those nodes, even when **Default Middle Anchor** is off or **Top-Level Constraints** would skip children.

## What Gets Mapped

### Shadows (`UIShadow`)

With **UI Shadows** on (default), Figma `DROP_SHADOW` effects become a `UIShadow` instance. Offset, blur, and spread are converted to scale against the element size. Stroke width is compensated so Roblox’s unstroked shadow edge lines up with Figma’s stroked edge.

- Image classes never get `UIShadow`
- Multiple drop shadows: the strongest one wins; inner shadows are ignored
- Hosts with `UIShadow` do **not** clip descendants (clipping would hide the offset)
- Native shadows do not inflate layout size

Turn **UI Shadows** off only if you want the older layout-inflation / property-field shadow path.

### Gradients (`UIGradient`)

The topmost visible gradient fill becomes a `UIGradient` (color + transparency stops, rotation, type). Linear, radial, angular (conical), and diamond (elliptical) are supported. Solid white sits under the gradient so the tint reads correctly.

- Applied on Frame, CanvasGroup, TextLabel, TextButton, ViewportFrame
- **Not** applied on `ImageLabel` / `ImageButton` (keep those as image paint), or on `ScrollingFrame` / `TextBox`
- Roughly six color stops max
- Fully transparent fills stay transparent; they are not “missing color” fallbacks

### Corners

Corner radius uses `UICorner` Offset in Figma pixels (not Scale). Stroked shapes add a half-stroke (center) or full-stroke (outside) boost so the outer silhouette matches Figma. Uniform radii set `CornerRadius`. Per-corner values (`topLeftRadius`, etc.) set the independent `UICorner` radii. That needs Studio’s **New UI Capabilities** beta.

### Text, fonts, and strokes

- Horizontal / vertical text align map to `TextXAlignment` / `TextYAlignment` (`JUSTIFIED` becomes Left)
- Font family + style become `Font.fromName` (styles like `Bold Italic` split into weight + style). Source Sans* maps to `SourceSansPro`; Inter maps toward BuilderSans; unknown families fall back to BuilderSans
- Strokes only import when weight is greater than zero and a paint is visible. Text strokes scale with glyph size so padded labels do not get huge outlines. Image classes strip `UIStroke`.

### Auto layout

Figma auto layout becomes `UIListLayout` (direction, wrap, spacing, alignment) plus padding attributes. Child sizing respects the padded parent box.

## Tags

Apply tags in Figma by appending them to the layer name, or with the tag list in the Figma plugin (applied tags on top with **-**, others below with **+**):

- `@GROUP`: Exports as a Frame container; does **not** export children
- `@IGNORE`: Does not export the element, and is hidden in parent auto image exports
- `@TEXTURE`: Like `@IGNORE` for the instance tree, but still paints into parent auto image exports
- `@INDEPENDENT`: Exports normally, but is hidden when a parent is auto-exported as an image
- `@FIT`: On image classes, imports with `ScaleType = Fit` instead of Stretch
- `@NO_CLIP`: Forces `ClipsDescendants = false` (overrides Clip Frames / Figma clipsContent)
- `@TEXT`: Exports as a text label
- `@TYPE_IMAGE`: Exports as an image label
- `@TYPE_BUTTON`: Exports as an image button
- `@TYPE_FRAME`: Exports as a frame
- `@TYPE_SCROLLING_FRAME`: Exports as a scrolling frame

Tags override the default class when inference alone is not enough.

## Issues?

See [Common Issues](./common-issues.md) if sizing, shadows, or rotation look wrong.
