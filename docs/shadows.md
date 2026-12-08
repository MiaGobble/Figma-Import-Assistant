# Shadows

With **UI Shadows** on (default in [Import Settings](./import-settings.md)), Figma `DROP_SHADOW` effects become a `UIShadow` instance. Offset, blur, and spread convert to scale against the element size. Stroke width is compensated so Roblox’s unstroked shadow edge lines up with Figma’s stroked edge.

- Image classes never get `UIShadow`. Their PNG already includes the glow, so the ImageLabel/ImageButton grows by blur + spread (+ offset), and children are inset/scaled against that larger layout size so they stay on the content box.
- Multiple drop shadows: the strongest one wins; inner shadows are ignored
- Hosts with `UIShadow` do not clip descendants (clipping would hide the offset)
- Native `UIShadow` does not inflate layout size

Turn **UI Shadows** off only for the older layout-inflation / property-field shadow path on non-image hosts.

If shadows look wrong: [Common Issues](./common-issues.md).
