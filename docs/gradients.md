# Gradients

With **Infer Gradients** on (default), the topmost visible gradient fill becomes a `UIGradient` (color + transparency stops, rotation, type). Linear, radial, angular (conical), and diamond (elliptical) are supported. Solid white sits under the gradient so the tint reads correctly.

- Applied on Frame, CanvasGroup, TextLabel, TextButton, ViewportFrame
- Not applied on `ImageLabel` / `ImageButton` (image paint stays), or on `ScrollingFrame` / `TextBox`
- Roughly six color stops max
- Fully transparent fills stay transparent; they are not “missing color” fallbacks

Toggle: [Import Settings](./import-settings.md). Missing gradients: [Common Issues](./common-issues.md).
