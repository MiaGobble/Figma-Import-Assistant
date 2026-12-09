# Image Mapping

Image mapping allows you to bulk-edit images in imported/created UI.

To use it:
1. Open the Studio plugin editor
2. Select a `ScreenGui` (or any descendant)
3. Click **Open Image Mapping**

![](/image-mapping-widget.gif)

The tree lists branches that contain an `ImageLabel` or `ImageButton`. Rows without an ID are highlighted.

Enter each `rbxassetid` (with or without the `rbxassetid://` prefix), then **Apply All Images**. The list refreshes on selection change and after apply.