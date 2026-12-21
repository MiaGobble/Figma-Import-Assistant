local Utility = {}

-- Services
const SelectionService = game:GetService("Selection")
const ChangeHistoryService = game:GetService("ChangeHistoryService")
const TextService = game:GetService("TextService")

-- Imports
local Pure = require(script.Parent.Pure)

const MAX_SCALED_TEXT_SIZE = 100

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

	-- Children of a ScrollingFrame scale with its canvas. Otherwise prefer layout size,
	-- for parents that were expanded for baked shadows / stroke.
	local CanvasSizeAttribute = parent:GetAttribute("FigmaCanvasSize")
	local LayoutSizeAttribute = parent:GetAttribute("FigmaLayoutSize")
	local SizeAttribute = parent:GetAttribute("FigmaSize")

	if typeof(CanvasSizeAttribute) == "Vector2" then
		Size = CanvasSizeAttribute
	elseif typeof(LayoutSizeAttribute) == "Vector2" then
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

-- Text wraps at width; pass 0 to keep it unwrapped.
function Utility.GetTextBounds(label : TextLabel, textSize : number, width : number) : Vector2?
	local BoundsParams = Instance.new("GetTextBoundsParams")
	BoundsParams.Text = label.Text
	BoundsParams.Font = label.FontFace
	BoundsParams.Size = textSize
	BoundsParams.Width = width

	local Ok, Bounds = pcall(TextService.GetTextBoundsAsync, TextService, BoundsParams)

	if not Ok or Bounds.X <= 0 or Bounds.Y <= 0 then
		return nil
	end

	return Bounds
end

-- Returns the bounds and size TextScaled picks inside box, before the label renders.
function Utility.GetScaledTextBounds(label : TextLabel, box : Vector2) : (Vector2?, number)
	local FittedBounds = nil
	local FittedSize = 0
	local Smallest = 1
	local Largest = MAX_SCALED_TEXT_SIZE

	while Smallest <= Largest do
		local TextSize = (Smallest + Largest) // 2
		local Bounds = Utility.GetTextBounds(label, TextSize, box.X)

		if not Bounds then
			break
		end

		local SpacedHeight = TextSize + (Bounds.Y - TextSize) * label.LineHeight

		if SpacedHeight <= box.Y and Bounds.X <= box.X then
			FittedBounds = Bounds
			FittedSize = TextSize
			Smallest = TextSize + 1
		else
			Largest = TextSize - 1
		end
	end

	return FittedBounds, FittedSize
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
