local Converter = {}

-- Constants
const COMMON_GUI_OBJECT_PROPERTIES = {
	"Name",
	"LayoutOrder",
	"Size",
	"Position",
	"AnchorPoint",
	"Visible",
	"BackgroundColor3",
	"BackgroundTransparency",
	"BorderColor3",
	"BorderSizePixel",
	"Rotation",
	"ZIndex",
	"ClipsDescendants",
	"AutomaticSize",
}

const IMAGE_PROPERTIES = {
	"Image",
	"ImageRectOffset",
	"ImageRectSize",
	"ImageColor3",
	"ImageTransparency",
	"ScaleType",
	"SliceCenter",
	"SliceScale",
}

const TEXT_PROPERTIES = {
	"Text",
	"TextColor3",
	"TextSize",
	"TextTransparency",
	"TextStrokeColor3",
	"TextStrokeTransparency",
	"TextWrapped",
	"TextScaled",
	"LineHeight",
	"RichText",
	"FontFace",
	"TextXAlignment",
	"TextYAlignment",
}

-- Services
const SelectionService = game:GetService("Selection")

-- Imports
local Packages = script.Parent.Parent.Parent.Packages
local Seam = require(Packages.Seam)

local function CopyProperties(source : Instance, target : Instance, propertyList : {string})
	for _, propertyName in propertyList do
		pcall(function()
			target[propertyName] = source[propertyName]
		end)
	end
end

function Converter.ConvertInstance(selectedInstance : Instance, targetClassName : string) : Instance?
	if not selectedInstance or (not selectedInstance:IsA("GuiObject") and not selectedInstance:IsA("ScreenGui")) then
		return nil
	end

	if selectedInstance.ClassName == targetClassName then
		return selectedInstance
	end

	local Parent = selectedInstance.Parent

	if not Parent then
		return nil
	end

	local NewObject = Instance.new(targetClassName)
	NewObject.Parent = Parent

	CopyProperties(selectedInstance, NewObject, COMMON_GUI_OBJECT_PROPERTIES)

	if selectedInstance:IsA("ImageLabel") or selectedInstance:IsA("ImageButton") then
		CopyProperties(selectedInstance, NewObject, IMAGE_PROPERTIES)
	end

	if selectedInstance:IsA("TextLabel") or selectedInstance:IsA("TextButton") or selectedInstance:IsA("TextBox") then
		CopyProperties(selectedInstance, NewObject, TEXT_PROPERTIES)
	end

	local Attributes = selectedInstance:GetAttributes()
	local AttributeCount = 0

	for _ in Attributes do
		AttributeCount += 1
	end

	if AttributeCount > 1 then
		for attributeName, attributeValue in Attributes do
			Seam.Attribute(attributeName)(NewObject, attributeValue)
		end
	else
		for attributeName, attributeValue in Attributes do
			NewObject:SetAttribute(attributeName, attributeValue)
		end
	end

	for _, child in selectedInstance:GetChildren() do
		child.Parent = NewObject
	end

	selectedInstance:Destroy()
	SelectionService:Set({NewObject})

	return NewObject
end

return Converter
