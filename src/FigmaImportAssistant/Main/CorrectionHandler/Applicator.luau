local Applicator = {}

-- Imports
local Main = script.Parent.Parent
local Packages = Main.Parent.Packages
local Utility = require(Main.Utility)
local Seam = require(Packages.Seam)

local function GetShadowExpansionAndOffset(shadow : {[string] : any}?) : (Vector2, Vector2)
	local SafeShadow = shadow or {}
	local Offset = SafeShadow.Offset or Vector2.new(0, 0)
	local Radius = SafeShadow.Radius or 0
	local Spread = SafeShadow.Spread or 0
	local Expansion = Vector2.new(Radius, Radius) + Vector2.new(Spread, Spread)

	return Expansion, Offset
end

local function ReadRelativeTransformComponents(data : {[string] : any}) : (number?, number?, number?, number?, number?, number?)
	local RelativeTransform = data.RelativeTransform

	if type(RelativeTransform) ~= "table" then
		return nil
	end

	local Row1 = RelativeTransform[1]
	local Row2 = RelativeTransform[2]

	if type(Row1) ~= "table" or type(Row2) ~= "table" then
		return nil
	end

	local A = tonumber(Row1[1])
	local C = tonumber(Row1[2])
	local X = tonumber(Row1[3])
	local B = tonumber(Row2[1])
	local D = tonumber(Row2[2])
	local Y = tonumber(Row2[3])

	if A == nil or B == nil or C == nil or D == nil or X == nil or Y == nil then
		return nil
	end

	return A, B, C, D, X, Y
end

local function RotateVector(vector : Vector2, rotationDegrees : number) : Vector2
	if rotationDegrees == 0 then
		return vector
	end

	local Radians = math.rad(rotationDegrees)
	local CosTheta = math.cos(Radians)
	local SinTheta = math.sin(Radians)

	return Vector2.new(
		vector.X * CosTheta + vector.Y * SinTheta,
		-vector.X * SinTheta + vector.Y * CosTheta
	)
end

local function ApplyAspectRatioConstraint(selectedInstance : Instance, aspectRatio : number)
	local Existing = selectedInstance:FindFirstChildOfClass("UIAspectRatioConstraint")

	if not Existing then
		Existing = Instance.new("UIAspectRatioConstraint")
		Existing.Parent = selectedInstance
	end

	Existing.AspectRatio = aspectRatio
end

local function RemoveAspectRatioConstraint(selectedInstance : Instance)
	local Existing = selectedInstance:FindFirstChildOfClass("UIAspectRatioConstraint")

	if Existing then
		Existing:Destroy()
	end
end

local function GetContextualParentSizeForChild(selectedInstance : Instance) : Vector2
	local Parent = selectedInstance.Parent
	local ParentSize = Utility.GetParentProperties(Parent)

	if not Parent or not Parent:IsA("GuiObject") then
		return ParentSize
	end

	if not Parent:FindFirstChildOfClass("UIListLayout") then
		return ParentSize
	end

	local PaddingLeft = tonumber(Parent:GetAttribute("FigmaAutoLayoutPaddingLeft")) or 0
	local PaddingRight = tonumber(Parent:GetAttribute("FigmaAutoLayoutPaddingRight")) or 0
	local PaddingTop = tonumber(Parent:GetAttribute("FigmaAutoLayoutPaddingTop")) or 0
	local PaddingBottom = tonumber(Parent:GetAttribute("FigmaAutoLayoutPaddingBottom")) or 0

	return Vector2.new(
		math.max(1, ParentSize.X - PaddingLeft - PaddingRight),
		math.max(1, ParentSize.Y - PaddingTop - PaddingBottom)
	)
end

function Applicator.ApplyChangesFromData(selectedInstance : Instance, data : {[string] : any})
	if not selectedInstance then
		return
	end

	local Size = Vector2.new(
		Utility.ToNumber(data.Size and data.Size.X, selectedInstance:GetAttribute("FigmaSize") and selectedInstance:GetAttribute("FigmaSize").X or 100),
		Utility.ToNumber(data.Size and data.Size.Y, selectedInstance:GetAttribute("FigmaSize") and selectedInstance:GetAttribute("FigmaSize").Y or 100)
	)

	local Position = Vector2.new(
		Utility.ToNumber(data.Position and data.Position.X, selectedInstance:GetAttribute("FigmaPosition") and selectedInstance:GetAttribute("FigmaPosition").X or 0),
		Utility.ToNumber(data.Position and data.Position.Y, selectedInstance:GetAttribute("FigmaPosition") and selectedInstance:GetAttribute("FigmaPosition").Y or 0)
	)

	Utility.CreateUndoMarkerStart()

	local SettingAttributes = {}

	for settingName, settingValue in data.Settings or {} do
		SettingAttributes[`FigmaSetting_{settingName}`] = settingValue
	end

	local SettingSeamProperties = {}

	for attributeName, attributeValue in SettingAttributes do
		SettingSeamProperties[Seam.Attribute(attributeName)] = attributeValue
	end

	Seam.New(selectedInstance, SettingSeamProperties)

	if selectedInstance:IsA("ScreenGui") then
		Seam.New(selectedInstance, {
			Name = data.Name or selectedInstance.Name,
			[Seam.Attribute("FigmaSize")] = Size,
			[Seam.Attribute("FigmaPosition")] = Position,
		})

		Utility.CreateUndoMarkerEnd()
		return
	end

	if not selectedInstance:IsA("GuiObject") then
		Utility.CreateUndoMarkerEnd()
		return
	end

	local AnchorPoint = Vector2.new(
		Utility.ToNumber(data.AnchorPoint and data.AnchorPoint.X, selectedInstance.AnchorPoint.X),
		Utility.ToNumber(data.AnchorPoint and data.AnchorPoint.Y, selectedInstance.AnchorPoint.Y)
	)

	local Stroke = Utility.ToNumber(data.Stroke, selectedInstance:GetAttribute("FigmaStrokeThickness") or 0)
	local ShadowExpansion, ShadowOffset = GetShadowExpansionAndOffset(data.Shadow)
	local CorrectedSize = Size + Vector2.new(Stroke * 2, Stroke * 2) + ShadowExpansion * 2 + ShadowOffset
	local CorrectedPosition = Position - Vector2.new(Stroke, Stroke) - ShadowExpansion + ShadowOffset / 2

	Seam.New(selectedInstance, {
		[Seam.Attribute("FigmaSize")] = Size,
		[Seam.Attribute("FigmaPosition")] = Position,
		[Seam.Attribute("FigmaShadowOffset")] = ShadowOffset,
		[Seam.Attribute("FigmaShadowRadius")] = data.Shadow and data.Shadow.Radius or 0,
		[Seam.Attribute("FigmaShadowSpread")] = data.Shadow and data.Shadow.Spread or 0,
	})

	local UsesLegacyXYPosition = data.PositionSource ~= "relativeTransform"
	local GeometrySize = Size
	local GeometryPosition = Position

	if UsesLegacyXYPosition then
		GeometrySize = CorrectedSize
		GeometryPosition = CorrectedPosition

		if selectedInstance.Parent:GetAttribute("FigmaStrokeThickness") then
			local ParentStrokeOffset = selectedInstance.Parent:GetAttribute("FigmaStrokeThickness") - Stroke
			GeometrySize -= Vector2.new(ParentStrokeOffset, ParentStrokeOffset) * 2
			GeometryPosition += Vector2.new(ParentStrokeOffset, ParentStrokeOffset)
		end

		if selectedInstance.Parent:GetAttribute("IsFigmaImportGroup") then
			GeometryPosition -= selectedInstance.Parent:GetAttribute("FigmaPosition")
		end
	end

	local Rotation = Utility.ToNumber(data.Rotation, selectedInstance.Rotation)
	local FinalPositionWithAnchor = nil
	local A, B, C, D, X, Y = ReadRelativeTransformComponents(data)

	if data.PositionSource == "relativeTransform" and A ~= nil then
		local AnchorOffsetPixels = Vector2.new(GeometrySize.X * AnchorPoint.X, GeometrySize.Y * AnchorPoint.Y)

		FinalPositionWithAnchor = Vector2.new(
			X + A * AnchorOffsetPixels.X + C * AnchorOffsetPixels.Y,
			Y + B * AnchorOffsetPixels.X + D * AnchorOffsetPixels.Y
		)
	else
		local AnchorOffsetPixels = Vector2.new(GeometrySize.X * AnchorPoint.X, GeometrySize.Y * AnchorPoint.Y)
		FinalPositionWithAnchor = GeometryPosition + RotateVector(AnchorOffsetPixels, Rotation)
	end

	local ParentContextSize = GetContextualParentSizeForChild(selectedInstance)
	local ScaledSize = UDim2.fromScale(GeometrySize.X / ParentContextSize.X, GeometrySize.Y / ParentContextSize.Y)
	local ScaledPosition = Utility.ConvertToContextualScale(selectedInstance, FinalPositionWithAnchor)

	Seam.New(selectedInstance, {
		ClipsDescendants = data.Settings and data.Settings.ClipDescendants ~= nil and data.Settings.ClipDescendants or selectedInstance.ClipsDescendants,
		LayoutOrder = Utility.ToNumber(data.LayoutOrder, selectedInstance.LayoutOrder),
		Size = ScaledSize,
		Position = ScaledPosition,
		Name = data.Name or selectedInstance.Name,
		AnchorPoint = AnchorPoint,
		Rotation = Rotation,
	})

	local AspectRatio = if GeometrySize.Y ~= 0 then GeometrySize.X / GeometrySize.Y else 1

	if data.Settings and data.Settings.IsAspectRatioConstrained == true then
		ApplyAspectRatioConstraint(selectedInstance, AspectRatio)
	else
		RemoveAspectRatioConstraint(selectedInstance)
	end

	Utility.ApplyImage(selectedInstance, data.Image)

	Seam.New(selectedInstance, {
		[Seam.Attribute("FigmaStrokeThickness")] = Stroke,
	})

	Utility.CreateUndoMarkerEnd()
end

return Applicator
