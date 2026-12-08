# Image Mapping

Bulk-edit image IDs on imported UI after assets exist on Roblox.

Sync sets `rbxassetid` values during [How to Import](./how-to-import.md). Use this page after clipboard imports, or to fix / swap ids later.

1. Open the Studio plugin editor
2. Select a `ScreenGui` (or any descendant)
3. Click **Open Image Mapping**

![](/image-mapping-widget.gif)

The tree lists branches that contain an `ImageLabel` or `ImageButton`. Rows without an ID are highlighted. Indent follows hierarchy.

Enter each `rbxassetid` (with or without the `rbxassetid://` prefix), then **Apply All Images**. The list refreshes on selection change and after apply. **Back to Editor** returns to the editor page.
