# Image Mapping

Bulk-edit image IDs on imported UI after assets exist on Roblox.

Sync sets `rbxassetid` values during [How to Import](./how-to-import.md). Use this page after clipboard imports, or to fix / swap ids later.

Select a `ScreenGui` (or any descendant), then **Open Image Mapping Widget**:

![](/image-mapping-widget.gif)

The tree lists branches that contain an `ImageLabel` or `ImageButton`. Rows without an ID are highlighted. Indent follows hierarchy.

Enter each `rbxassetid` (with or without the `rbxassetid://` prefix), then **Apply All Images**. The widget refreshes on selection change and after apply.
