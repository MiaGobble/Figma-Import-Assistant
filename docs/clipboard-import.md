# Clipboard Import

You can import UI from Figma using your clipboard instead of syncing; this mode of import is known as "opportunistic" importing. This is a great option if you want an alternative to downloading a computer application, with the main drawback being that you cannot auto export/import images.

::: warning
Install the Figma plugin first. [Getting Started](./intro.md).
:::

To start, use opportunistic view in Figma:

![](/figma-plugin.png)

1. Apply [tags](./tags.md) when you need a specific class or to skip / group nodes
2. Select the full UI or a child section
3. Click **Export Selection**, then **Copy JSON** (**Clear** empties the buffer)

![](/selected-frame.png)

4. In Studio, open **Open Editor**, then select the parent:
   - a `ScreenGui` for a full import, or
   - a child `GuiObject` under that `ScreenGui` for a subtree export
5. Under **Opportunistic Import**, set the toggles you want, paste into the JSON box, and click **Import Now**

Those toggles are the same [Import Settings](./import-settings.md) as Sync. On Import Now they are written as attributes on the owning `ScreenGui`, then the tree is built.

To finish, upload images on Roblox, then apply ids with [Image Mapping](./image-mapping.md) (preferred) or the property Image Id field.