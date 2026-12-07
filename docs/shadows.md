# Shadows

With **UI Shadows** on (default in [Import Settings](./import-settings.md)), Figma `DROP_SHADOW` effects become a `UIShadow` instance. Offset, blur, and spread convert to scale against the element size. Stroke width is compensated so Roblox’s unstroked shadow edge lines up with Figma’s stroked edge.

- Image classes never get `UIShadow`
- Multiple drop shadows: the strongest one wins; inner shadows are ignored
- Hosts with `UIShadow` do not clip descendants (clipping would hide the offset)
- Native shadows do not inflate layout size

Turn **UI Shadows** off only for the older layout-inflation / property-field shadow path.

If shadows look wrong: [Common Issues](./common-issues.md).
