# Shadows

With **UI Shadows** on (default in [Import Settings](./import-settings.md)), Figma drop shadows and inner shadows become `UIShadow` instances. Offset, blur, and spread convert to scale against the element size. Roblox blurs wider than Figma for the same number, so expect a smaller blur in Studio than the one you typed in Figma. Stroke width is compensated so Roblox’s unstroked shadow edge lines up with Figma’s stroked edge.

- Image classes never get `UIShadow`. Their PNG already includes the glow. Studio sizes the ImageLabel/ImageButton to Figma `absoluteRenderBounds` (same box `exportAsync` uses) and insets children into the content box. If bounds are missing, it falls back to blur/spread estimates.
- Frame hosts with **UI Shadows** on keep Figma width/height unchanged. `UIStroke` / `UIShadow` draw outside the rect; layout is not inflated (inflating caused empty gaps above children).
- Text shadows follow the letters. Roblox can't blur letters very far, so once the blur is more than a quarter of the text size, the importer draws a soft glow behind the text instead. The glow is sized from the text at import, so re-import if you change the text a lot.
- Every drop shadow imports as its own `UIShadow`, layered like in Figma. The strongest one is named `FigmaUIShadow`, and that's the one the editor's shadow fields change. The others are named `FigmaExtraShadow`
- Every inner shadow imports too, as a `UIShadow` with `Inset` on. Text and layers without a fill skip them
- Hosts with `UIShadow` do not clip descendants (clipping would hide the offset)

Turn **UI Shadows** off only for the older layout-inflation / property-field shadow path on non-image hosts.

If shadows look wrong: [Common Issues](./common-issues.md).
