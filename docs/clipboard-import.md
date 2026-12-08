# Clipboard Import

Export JSON from Figma, paste it in Studio, then map images yourself. Sync (layout + Open Cloud images) is [How to Import](./how-to-import.md).

Use this when you do not want Open Cloud uploads, or when you are editing a tree that already exists under a `ScreenGui`.

::: warning
Install the Figma plugin first. [Getting Started](./intro.md).
:::

Classic export is gone. **Open Opportunistic View** is the clipboard path now.

Opportunistic view in Figma:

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

::: tip
Paste accepts plain JSON or JSON in a markdown code fence. Invisible layers still export (`visible` is stored). `@IGNORE` and `@TEXTURE` drop a node from the instance tree.
:::

Upload images on Roblox, then apply ids with [Image Mapping](./image-mapping.md) (preferred) or the property Image Id field.
