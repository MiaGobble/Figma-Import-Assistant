---
sidebar_position: 3
---

# Auto Importing
The biggest feature of this plugin is automatic importing from Figma.

:::warning
You will need the Figma plugin for this to work. See [Getting Started](./intro.md) for more info on installation!
:::

Your Figma plugin should look like this:

![](../static/figma-plugin.png)

Auto import infers frames, text, strokes, layout, corners (including per-corner radii), gradients (with alpha), and related styling from the Figma export. Turn **Infer Gradients** off if you do not want `UIGradient` instances. Gradients are not applied to `ImageLabel` / `ImageButton` (keep those as image paint). Per-corner rounding needs Studio's **New UI Capabilities** beta for independent `UICorner` radii.

# How to Import
To import, first apply tags (see the tags section below) using the Figma plugin. Then select what you want to export: the full UI, or just a child section (for example only the sidebar or one settings panel).

![](../static/selected-frame.png)

Click *export selection*, then *copy JSON*.

In Roblox Studio, select the parent that should receive those nodes:
* a `ScreenGui` for a full import, or
* a child `GuiObject` under that `ScreenGui` when you only exported a subtree from Figma

Paste the JSON into the auto import section and click *auto import*. Settings still live on the owning `ScreenGui`.

**You will need to upload the images and apply them yourself!** You can apply images either through:
* Property input (not recommended)
* Image mapping (recommended)

See the [Image Mapping](./image-mapping.md) page for more information.

# Tags
You can apply any of the following tags in Figma:
* `@GROUP`: Does not export child elements
* `@IGNORE`: Does not export the element
* `@TEXT`: Exports the element as a text label
* `@TYPE_IMAGE`: Exports the element as an image label
* `@TYPE_BUTTON`: Exports the element as an image button
* `@TYPE_FRAME`: Exports the element as a frame
* `@TYPE_SCROLLING_FRAME`: Exports the element as a scrolling frame

Tags are used to change import behavior. You can manually add tags by appending them to element names, or by selecting elements and clicking tag buttons in the plugin.

# Issues?
You might have issues when auto-importing. Check out the [Common Issues](./common-issues.md) page for more info.