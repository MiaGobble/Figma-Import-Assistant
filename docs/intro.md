# Getting Started

Figma Importer Assistant builds Roblox UI from Figma. Sync is the main path: install Sync Host, pair both plugins, send a selection.

You need all three:

1. The Roblox Studio plugin
2. The Figma plugin
3. Sync Host

Clipboard JSON (no Open Cloud) is still supported as [Clipboard Import](./clipboard-import.md). Prefer Sync unless you have a reason not to.

## Why this instead of "fully automatic"?

Full automation usually means you lose control and get a result you did not want.

Other Figma→Roblox tools still leave you fighting device scaling, aspect ratios, and reclassing. Here you keep control over how frames, text, images, and layout land in Studio, including structure that holds across resolutions.

## Install the Roblox plugin

***[Creator Hub](https://create.roblox.com/store/asset/17426771250/Figma-Importer-Assistant)***

::: info
Creator Hub installs update automatically. As of v2.2.0, `.rbxm` downloads are not offered.
:::

## Install the Figma plugin

***[Figma Community](https://www.figma.com/community/plugin/1474417780898732294/roblox-figma-importer-assistant)***

Required for Sync and for clipboard export.

## Install Sync Host

Sync Host runs on your machine. It pairs Figma with Studio and uploads images through Open Cloud (Figma cannot call `apis.roblox.com` directly).

1. Download the installer from [GitHub Releases](https://github.com/MiaGobble/Figma-Import-Assistant/releases)
2. Install (`Setup.exe` on Windows, `.dmg` on macOS, `.AppImage` / `.deb` on Linux)
3. Open **Figma Importer Assistant Sync Host**
4. Click **Enable Sync**

**Enable on startup** and **Allow in background** default on. With background allowed, closing the window keeps Sync in the tray.

Next: [How to Import](./how-to-import.md).

::: tip
Windows SmartScreen on unsigned builds: **More info** → **Run anyway** when the file is from this repo’s Releases page.
:::

## Support

Feedback on the Roblox plugin page or the [DevForum post](https://devforum.roblox.com/t/v120-figma-importer-assistant-a-faster-way-to-create-your-ui/2961561) helps. Using the plugin already counts. If you want to do more, play my games.
