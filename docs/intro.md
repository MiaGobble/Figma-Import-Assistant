# Getting Started

Figma Importer Assistant builds Roblox UI from Figma. Sync is the primary workflow: install Sync Host, pair the plugins, send a selection.

You need:

1. The Roblox Studio plugin
2. The Figma plugin
3. Sync Host

Clipboard import (no Open Cloud) is [Clipboard Import](./clipboard-import.md).

## Better Than Alternatives? Yes!

Automating everything usually means you lose control and get a result you did not want.

Other tools still leave you fighting device scaling, aspect ratios, and reclassing. Here you keep control over how frames, text, images, and layout land in Studio, including modular structure across resolutions.

## Installing the Roblox Plugin

***[Creator Hub](https://create.roblox.com/store/asset/17426771250/Figma-Importer-Assistant)***

::: info
Creator Hub installs update automatically. As of v2.2.0, `.rbxm` downloads are not offered.
:::

## Installing the Figma Plugin

***[Figma Community](https://www.figma.com/community/plugin/1474417780898732294/roblox-figma-importer-assistant)***

Required for Sync and for clipboard export.

## Installing Sync Host

Sync Host runs locally. It pairs Figma with Studio and uploads images through Open Cloud.

1. Download the installer from [GitHub Releases](https://github.com/MiaGobble/Figma-Import-Assistant/releases)
2. Install (`Setup.exe` on Windows, `.dmg` on macOS, `.AppImage` / `.deb` on Linux)
3. Open **Figma Importer Assistant Sync Host**
4. Click **Enable Sync**

**Enable on startup** and **Allow in background** default on. With background allowed, closing the window keeps Sync in the tray.

Next: [How to Import](./how-to-import.md).

::: tip
Windows SmartScreen on unsigned builds: **More info** → **Run anyway** when the file is from this repo’s Releases page.
:::

## Support This Plugin

Feedback on the Roblox plugin page or the [DevForum post](https://devforum.roblox.com/t/v120-figma-importer-assistant-a-faster-way-to-create-your-ui/2961561) helps. Using the plugin is already support. If you want to do more, play my games.
