# Getting Started

Figma Importer Assistant builds Roblox UI from Figma.

At minimum, you need both
1. The Roblox Studio plugin
2. The Figma plugin

You will likely be using sync mode with this plugin for automatic image exports/imports. If so, you will also need to download the sync host.

## Why is this plugin cooler than others?

To begin, this plugin is and will always be free and open-source. That already is a huge advantage over other importers.

Practically speaking, this plugin does everything for you and on your local machine. You can export from Figma and import to Studio with near-perfect parity, with support for different device resolutions using scaling and aspect ratios! When possible, this plugin will also try to use Roblox instances over images, including for shadows, corners, text, gradients, and more.

This plugin is created by somebody who frequently has to import UI as part of their work. This means you can expect features to always get better over time as needs are met.

So not only do you have all of the features of other plugins (and for free), but everything you do is on your machine (instead of running through a server other plugins host). This is better for your privacy, but practically speaking, it's great for sync speed. Everything is polished and snappy like it should be.

## Install the Roblox plugin

***[Creator Hub](https://create.roblox.com/store/asset/17426771250/Figma-Importer-Assistant)***

::: info
Creator Hub installs update automatically. As of v2.2.0, `.rbxm` downloads are not offered.
:::

## Install the Figma plugin

***[Figma Community](https://www.figma.com/community/plugin/1474417780898732294/roblox-figma-importer-assistant)***

## Install Sync Host

Sync Host runs on your machine. It pairs Figma with Studio and uploads images through Open Cloud (Figma cannot call `apis.roblox.com` directly).

1. Download the installer from [GitHub Releases](https://github.com/MiaGobble/Figma-Import-Assistant/releases)
2. Install (`Setup.exe` on Windows, `.dmg` on macOS, `.AppImage` / `.deb` on Linux)
3. Open **Figma Importer Assistant Sync Host**. Sync turns on by itself

**Enable on startup** and **Allow in background** default on. With background allowed, closing the window keeps Sync in the tray.

Next: [How to Import](./how-to-import.md).

::: tip
Uh oh, Windows users might see a scary screen from Windows SmartScreen! Don't click "Don't Run"; this only appears because the application is unsigned. I'll work on getting this fixed.

In the meantime, press **More info** → **Run anyway**.
:::

## Support

Feedback on the Roblox plugin page or the [DevForum post](https://devforum.roblox.com/t/v120-figma-importer-assistant-a-faster-way-to-create-your-ui/2961561) helps. Using the plugin already counts. If you want to do more, play my games.

Really want to go above and beyond? [Buy me a coffee](https://ko-fi.com/igottic), I'd love some energy to keep developing.
