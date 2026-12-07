# Getting Started

It's a shame that Roblox Studio doesn't natively support Figma imports, but with the help of this plugin, you can make the import process easier!

This plugin gives you tools to either manually or automatically import your UI from Figma into Roblox.

Features include:

- Auto importing that infers frames, text, strokes, auto layout, corners, fonts, and opacity
- Native `UIShadow` and `UIGradient` mapping from Figma effects / fills
- Manual property tools in Figma units (position, size, stroke, shadow, anchors)
- Scaling and aspect ratio tools so UI holds up across devices
- A companion Figma plugin for tags, opportunistic JSON export, and **sync** (Open Cloud image upload + localhost relay)
- Image mapping to bulk-apply uploaded asset IDs (still useful outside sync)
- Instance create / convert helpers
- Per-import toggles for shadows, gradients, clips, CanvasGroups, and more

For live sync with automatic image uploads, see [Sync mode](./sync.md).

## Better Than Alternatives? Yes!

Let's face it, automating everything leads to a lack of customization and gives you a result you weren't hoping for.

With other tools, you still have to put in the extra work to make it work with different devices via contextual scaling and aspect ratio constraints. With this plugin, you can customize how you import your content without the headache of scaling, aspect ratios, positioning, reclassing, and most importantly, how modular the UI is.

With auto-import, you can customize a blockout to automatically be generated in just moments. All that's needed is for you to export the images!

## Installing the Roblox Plugin

***For the easiest option, get it from the creator store: [Creator Hub page](https://create.roblox.com/store/asset/17426771250/Figma-Importer-Assistant).***

::: info
Downloading it from the Creator Hub ensures that you receive automatic updates. If you want finer control though, download it from releases.
:::

Alternatively, download it from the [GitHub releases page](https://github.com/MiaGobble/Figma-Import-Assistant/releases). If you get it from the GitHub releases page, you can install it by inserting the `.rbxm` file into Studio, right-clicking it, and clicking "save as local plugin".

## Installing the Figma Plugin

You will need the Figma plugin in order to do automatic importing.

***You can get the plugin [on Figma from the plugin page](https://www.figma.com/community/plugin/1474417780898732294/roblox-figma-importer-assistant).***

*For OLD VERSIONS ONLY*, you can get it from the GitHub releases page. Once downloaded:

- Unzip `app` folder
- In Figma, go to Plugins -> Development -> Import plugin from manifest
- Go to the unzipped App folder and import the file named "manifest"

## Support This Plugin

Please leave a reply on either the Roblox plugin page or [the DevForum post](https://devforum.roblox.com/t/v120-figma-importer-assistant-a-faster-way-to-create-your-ui/2961561) with your feedback, good or bad!

Simply using this plugin supports me. If you want to do more, feel free to play my games.
