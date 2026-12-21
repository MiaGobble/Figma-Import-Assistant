# Text and Strokes

## Text and fonts

With **Infer Text** on (default), TEXT nodes become `TextLabel`. **Scale Text** sets `TextScaled`, then pads the box so text comes out the same size as in Figma, even when the box has room to spare.

- Horizontal / vertical align map to `TextXAlignment` / `TextYAlignment` (`JUSTIFIED` becomes Left)
- A custom Figma line height becomes `LineHeight`
- Font family + style become `Font.fromName` (styles like `Bold Italic` split into weight + style). Source Sans* maps to `SourceSansPro`; Inter maps toward BuilderSans; unknown families fall back to BuilderSans

Force a text label with `@TEXT` ([Tags](./tags.md)). Settings: [Import Settings](./import-settings.md).

## Strokes

With **Infer Strokes** on, strokes import when weight is greater than zero and a paint is visible. Imported strokes use `StrokeSizingMode = ScaledSize`, with thickness converted from Figma pixels against element size and viewport baseline. Text strokes scale with glyph size so padded labels do not get huge outlines. Image classes strip `UIStroke`.
