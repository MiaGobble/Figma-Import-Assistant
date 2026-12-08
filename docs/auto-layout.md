# Auto Layout

With **Infer Layout** on (default), Figma auto layout becomes `UIListLayout` (direction, wrap, spacing, alignment) plus `UIPadding`. Spacing and padding use scale against the container axis / size so the layout holds across resolutions. Child sizing respects the padded parent box. Flex sizing on the list is left off so children do not shrink unexpectedly.

Settings: [Import Settings](./import-settings.md).
