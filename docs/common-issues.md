# Common Issues

## Sync Host will not connect

**Problem**: Figma or Studio reports Sync Host disconnected or unreachable, or **Enable Sync** fails.

**Reason**: Sync Host is stopped, port `3847` is in use, or Studio is in play mode (Sync is edit-mode only).

**Solution**:

1. Open Sync Host and click **Enable Sync**
2. Confirm status is not Stopped and the port is `3847`
3. In Figma, click **Start Sync**
4. In Studio, stop playtesting, then **Connect to Sync**
5. If the port is busy, quit the other Sync Host instance and Enable Sync again

Windows SmartScreen on the installer: **More info** → **Run anyway** for Releases builds from this repo.

## Open Cloud upload fails

**Problem**: Sync export fails during image upload, or setup rejects the key.

**Reason**: Missing or wrong API key / user id, or the key lacks `asset:write`.

**Solution**: In Figma, open Open Cloud setup again. Create a key with Assets → Write, paste your numeric user id, save. Confirm Sync Host is enabled, then retry **Export / Send to Studio**.

## Figma timed out in Studio

**Problem**: Studio shows **Figma timed out** shortly after Connect.

**Reason**: Studio waits about 3 seconds for Figma to pair. If Figma is not already on Sync (or Sync Host is down), Studio disconnects.

**Solution**: Start Sync in Figma first, confirm Sync Host is enabled, then Connect in Studio.

## Shadows look wrong or get clipped

**Problem**: Drop shadows are cut off, missing, or layout looks inflated.

**Reason**: With **UI Shadows** on (default), frame drop shadows become `UIShadow` and do not change layout size (so children stay flush with the content box). Image classes never get `UIShadow`; their PNG already includes the glow, so the importer sizes the ImageLabel to `absoluteRenderBounds` and insets children. Hosts with a shadow turn **Clip Descendants** off. With **UI Shadows** off, non-image hosts use the older property / inflation path.

**Solution**: Leave **UI Shadows** on. Re-export/import if an image glow is clipped or stretched. If a frame shadow is clipped, check clipping on the host. Details: [Shadows](./shadows.md).

## Device resolutions shift the UI

**Problem**: Ultrawide / mobile / other aspect ratios shift the UI after import.

**Reason**: `UIAspectRatioConstraint` behavior.

**Solution**: Disable aspect ratio on the instance, or use anchor `0.5, 0.5` (**Default Middle Anchor**, or the property fields).

## Sizing issues

**Problem**: Size does not match Figma.

**Reason**: Often the same aspect-ratio constraint, or a weak parent frame size in Figma.

**Solution**: Disable aspect ratio, or re-check the Figma parent frame (1920×1080 is the usual default). Sync also requires a valid parent `rootSize`.

## Wrong instance classes

**Problem**: Nodes land as the wrong class (often `ImageLabel`).

**Reason**: No tags, and Infer Frames / Infer Text are off (or the layer needed `@TYPE_*` / `@TEXT`).

**Solution**: Turn inference on ([Import Settings](./import-settings.md)), or [tag](./tags.md) in Figma.

## Gradients missing

**Problem**: A Figma gradient did not become a `UIGradient`.

**Reason**: **Infer Gradients** is off, the fill is not the topmost visible gradient, or the host skips gradients (`ImageLabel` / `ImageButton` keep image paint; `ScrollingFrame` / `TextBox` are skipped).

**Solution**: Enable Infer Gradients, use a supported host, or keep image paint on image classes. Details: [Gradients](./gradients.md).

## Rotated elements land wrong

**Problem**: Rotated layers land in the wrong place.

**Reason**: Figma and Roblox disagree on rotation origins. The exporter includes `relativeTransform` when it can. Middle anchoring helps when transforms are awkward. Vector rasters always force middle anchor.

**Solution**: Leave **Default Middle Anchor** on, or set Anchor Point to `0.5, 0.5` and nudge in the property panel.

## Plugin does nothing in play mode

**Problem**: The Studio plugin will not open, apply changes, or connect to Sync while the game is running.

**Reason**: Edit-mode only (including Sync WebSockets).

**Solution**: Stop playtesting, then use the plugin.

## Issue not here?

Report it on the [DevForum post](https://devforum.roblox.com/t/v120-figma-importer-assistant-a-faster-way-to-create-your-ui/2961561) or GitHub.
