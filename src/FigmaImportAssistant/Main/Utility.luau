local Utility = {}

-- Services
const SelectionService = game:GetService("Selection")
const ChangeHistoryService = game:GetService("ChangeHistoryService")

-- Imports
local Pure = require(script.Parent.Pure)

function Utility.ToNumber(value : unknown, fallback : number) : number
	return Pure.ToNumber(value, fallback)
end

function Utility.GetDictionaryLength(dictionary : {[any] : any}) : number
	return Pure.GetDictionaryLength(dictionary)
end

function Utility.GetParentProperties(parent : Instance?) : (Vector2, Vector2)
	local Size = Vector2.new(1920, 1080)
	local Position = Vector2.new(0, 0)

	if not parent then
		return Size, Position
	end

	-- Prefer layout size when the parent was expanded for baked shadows / stroke.
	local LayoutSizeAttribute = parent:GetAttribute("FigmaLayoutSize")
	local SizeAttribute = parent:GetAttribute("FigmaSize")

	if typeof(LayoutSizeAttribute) == "Vector2" then
		Size = LayoutSizeAttribute
	elseif typeof(SizeAttribute) == "Vector2" then
		Size = SizeAttribute
	end

	local PositionAttribute = parent:GetAttribute("FigmaPosition")

	if typeof(PositionAttribute) == "Vector2" then
		Position = PositionAttribute
	end

	return Size, Position
end

function Utility.ConvertToContextualScale(object : Instance, pixels : Vector2) : UDim2
	local ParentSize = Utility.GetParentProperties(object.Parent)
	local Scale = pixels / ParentSize

	return UDim2.fromScale(Scale.X, Scale.Y)
end

function Utility.ApplyImage(imageLabel : Instance, image : string)
	if not (imageLabel:IsA("ImageLabel") or imageLabel:IsA("ImageButton")) then
		return
	end

	pcall(function()
		local AssetId = image:gsub("rbxassetid://", "")
		local ImageObject = imageLabel :: ImageLabel
		ImageObject.Image = `rbxassetid://{AssetId}`
	end)
end

function Utility.GetSelectedItem() : Instance?
	local Selected = SelectionService:Get()

	return Selected[1]
end

function Utility.CreateUndoMarkerStart()
	ChangeHistoryService:SetWaypoint("FigmaAssistantMarkerStart")
end

function Utility.CreateUndoMarkerEnd()
	ChangeHistoryService:SetWaypoint("FigmaAssistantMarkerEnd")
end

return Utility
