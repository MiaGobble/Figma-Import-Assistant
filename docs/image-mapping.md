# Image Mapping

Image mapping bulk-edits image IDs on imported UI after you have uploaded assets to Roblox.

Select a `ScreenGui` (or any descendant under one), then click **Open Image Mapping Widget** in the Image Mapping section. You should see something like this:

![](/image-mapping-widget.gif)

The tree only lists branches that contain an `ImageLabel` or `ImageButton`. Rows without an ID are highlighted so missing images are easy to spot. Indent follows hierarchy depth.

Enter each `rbxassetid` (with or without the `rbxassetid://` prefix), then click **Apply All Images**. The widget refreshes when your selection changes and again after apply.
