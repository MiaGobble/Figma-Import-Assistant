# Gradients

With **Infer Gradients** on (default), the topmost visible gradient fill becomes a `UIGradient` (color + transparency stops, rotation, type). Linear, radial, angular (conical), and diamond (elliptical) are supported. Solid white sits under the gradient so the tint reads correctly.

Here are some handy details about that:
- It only applies on Frame, CanvasGroup, TextLabel, TextButton, ViewportFrame
- It is not applied on `ImageLabel` / `ImageButton`, or on `ScrollingFrame` / `TextBox`
- You can have roughly six color stops max
- Fully transparent fills stay transparent

Toggle: [Import Settings](./import-settings.md). Missing gradients: [Common Issues](./common-issues.md).
