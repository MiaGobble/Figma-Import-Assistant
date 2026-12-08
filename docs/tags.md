# Tags

Apply tags in Figma by appending them to the layer name (`Panel@NO_CLIP`), or with the tag list in the Figma plugin (applied tags on top with **-**, others below with **+**). Tags work in Sync mode and in Opportunistic view.

| Tag | Effect |
| --- | --- |
| `@GROUP` | Exports as a Frame container; does **not** export children |
| `@IGNORE` | Omits the element; hidden in parent auto image exports |
| `@TEXTURE` | Like `@IGNORE` for the instance tree, but still paints into parent auto image exports |
| `@INDEPENDENT` | Exports normally; hidden when a parent is auto-exported as an image |
| `@FIT` | On image classes, `ScaleType = Fit` instead of Stretch |
| `@NO_CLIP` | Forces `ClipsDescendants = false` (overrides Clip Frames / Figma clipsContent) |
| `@TEXT` | Exports as a text label |
| `@TYPE_IMAGE` | Exports as an image label |
| `@TYPE_BUTTON` | Exports as an image button |
| `@TYPE_FRAME` | Exports as a frame |
| `@TYPE_SCROLLING_FRAME` | Exports as a scrolling frame |

Tags override class inference when Infer Frames / Infer Text alone are not enough. See [Import Settings](./import-settings.md).
