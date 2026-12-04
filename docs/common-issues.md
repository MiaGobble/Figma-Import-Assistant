# Common Issues

Sometimes automatic (or manual) importing fights you on size, position, or class type. Most of these are expected once you know how the settings work.

## Shadows Look Wrong or Get Clipped

**Problem**: Drop shadows are cut off, missing, or the old “layout got bigger” behavior shows up.

**Reason**: With **UI Shadows** on (default), Figma drop shadows become native `UIShadow`. That path does not inflate layout size, and hosts with a shadow turn **Clip Descendants** off so the offset is visible. Image classes never get `UIShadow`. If **UI Shadows** is off, the plugin falls back to the older property / inflation path, which is easier to knock out of alignment.

**Solution**: Leave **UI Shadows** on for new imports. If a shadow is clipped, check that the host is not clipping descendants. If you intentionally use the legacy path, expect to tweak Shadow Offset / Spread / Radius in the property panel.

## Device Resolutions Affecting Position

**Problem**: After import, ultrawide / mobile / other aspect ratios shift the UI.

**Reason**: `UIAspectRatioConstraint` behavior. It is expected.

**Solution**: Disable aspect ratio on the instance, or set the anchor to `0.5, 0.5` (Auto Import’s **Default Middle Anchor**, or the property fields).

## Sizing Issues

**Problem**: Something is not the size you expected.

**Reason**: Often the same aspect-ratio constraint behavior.

**Solution**: Disable aspect ratio, or re-check the Figma parent frame size (1920x1080 is the usual default).

## Elements Not Importing as Correct Types

**Problem**: Nodes come in as the wrong class (often `ImageLabel`).

**Reason**: No tags, and Infer Frames / Infer Text are off (or the layer needed an explicit `@TYPE_*` / `@TEXT` tag).

**Solution**: Turn inference on, or tag in Figma. See [Auto Importing](./auto-importing.md).

## Gradients Missing

**Problem**: A Figma gradient did not become a `UIGradient`.

**Reason**: **Infer Gradients** is off, the fill is not the topmost visible gradient, or the host cannot take a gradient (`ImageLabel` / `ImageButton` keep image paint; `ScrollingFrame` / `TextBox` are skipped).

**Solution**: Enable Infer Gradients, put the gradient on a supported host, or keep image paint for image classes.

## Rotated Elements Don't Import Correctly

**Problem**: Rotated layers land in weird positions.

**Reason**: Figma and Roblox disagree on rotation origins. The exporter includes `relativeTransform` when it can, and the Studio plugin prefers that. Middle anchoring still helps when transforms are awkward.

**Solution**: Turn on **Default Middle Anchor** for the import, or set Anchor Point to `0.5, 0.5` and nudge with the property panel.

## Plugin Does Nothing in Play Mode

**Problem**: The Studio plugin will not open or apply changes while the game is running.

**Reason**: The plugin is edit-mode only.

**Solution**: Stop playtesting, then use the plugin.

## Issue Not Here?

If you don't see your issue here, it may be a bug. Please report it on the [DevForum post](https://devforum.roblox.com/t/v120-figma-importer-assistant-a-faster-way-to-create-your-ui/2961561) or GitHub.
