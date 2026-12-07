# Corners

With **Infer Corners** on (default), corner radius uses `UICorner` Offset in Figma pixels (not Scale). Stroked shapes add a half-stroke (center) or full-stroke (outside) boost so the outer silhouette matches Figma.

Uniform radii set `CornerRadius`. Per-corner values (`topLeftRadius`, etc.) set the independent `UICorner` radii. That needs Studio’s **New UI Capabilities** beta.

Related: **Clip Frames** and **Rounded As CanvasGroup** in [Import Settings](./import-settings.md). `@NO_CLIP` in [Tags](./tags.md).
