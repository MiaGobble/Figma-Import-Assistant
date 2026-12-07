# Common Issues

## Sync Host Will Not Connect

**Problem**: Figma or Studio reports Sync Host disconnected or unreachable, or **Enable Sync** fails.

**Reason**: Sync Host is stopped, port `3847` is in use, or Studio is in play mode (Sync is edit-mode only).

**Solution**:

1. Open Sync Host and click **Enable Sync**
2. Confirm status is not Stopped and the port is `3847`
3. In Figma, click **Start Sync**
4. In Studio, stop playtesting, then **Connect to Sync**
5. If the port is busy, quit the other Sync Host instance and Enable Sync again

Windows SmartScreen on the installer: **More info** → **Run anyway** for Releases builds from this repo.

## Open Cloud Upload Fails

**Problem**: Sync export fails during image upload, or setup rejects the key.

**Reason**: Missing or wrong API key / user id, or the key lacks `asset:write`.

**Solution**: In Figma, open Open Cloud setup again. Create a key with Assets → Write, paste your numeric user id, save. Confirm Sync Host is enabled, then retry **Export / Send to Studio**.

## Shadows Look Wrong or Get Clipped

**Problem**: Drop shadows are cut off, missing, or layout looks inflated.

**Reason**: With **UI Shadows** on (default), drop shadows become `UIShadow`. That path does not inflate layout size. Hosts with a shadow turn **Clip Descendants** off. Image classes never get `UIShadow`. With **UI Shadows** off, the older property / inflation path runs instead.

**Solution**: Leave **UI Shadows** on. If a shadow is clipped, check clipping on the host. On the legacy path, tweak Shadow Offset / Spread / Radius in the property panel. Details: [Shadows](./shadows.md).

## Device Resolutions Affecting Position

**Problem**: Ultrawide / mobile / other aspect ratios shift the UI after import.

**Reason**: `UIAspectRatioConstraint` behavior.

**Solution**: Disable aspect ratio on the instance, or use anchor `0.5, 0.5` (**Default Middle Anchor**, or the property fields).

## Sizing Issues

**Problem**: Size does not match Figma.

**Reason**: Often the same aspect-ratio constraint.

**Solution**: Disable aspect ratio, or re-check the Figma parent frame (1920x1080 is the usual default).

## Elements Not Importing as Correct Types

**Problem**: Nodes land as the wrong class (often `ImageLabel`).

**Reason**: No tags, and Infer Frames / Infer Text are off (or the layer needed `@TYPE_*` / `@TEXT`).

**Solution**: Turn inference on ([Import Settings](./import-settings.md)), or [tag](./tags.md) in Figma.

## Gradients Missing

**Problem**: A Figma gradient did not become a `UIGradient`.

**Reason**: **Infer Gradients** is off, the fill is not the topmost visible gradient, or the host skips gradients (`ImageLabel` / `ImageButton` keep image paint; `ScrollingFrame` / `TextBox` are skipped).

**Solution**: Enable Infer Gradients, use a supported host, or keep image paint on image classes. Details: [Gradients](./gradients.md).

## Rotated Elements Don't Import Correctly

**Problem**: Rotated layers land in the wrong place.

**Reason**: Figma and Roblox disagree on rotation origins. The exporter includes `relativeTransform` when it can. Middle anchoring helps when transforms are awkward.

**Solution**: Turn on **Default Middle Anchor**, or set Anchor Point to `0.5, 0.5` and nudge in the property panel.

## Plugin Does Nothing in Play Mode

**Problem**: The Studio plugin will not open, apply changes, or connect to Sync while the game is running.

**Reason**: Edit-mode only (including Sync WebSockets).

**Solution**: Stop playtesting, then use the plugin.

## Issue Not Here?

Report it on the [DevForum post](https://devforum.roblox.com/t/v120-figma-importer-assistant-a-faster-way-to-create-your-ui/2961561) or GitHub.
