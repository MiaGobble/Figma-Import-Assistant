local Applicator = {}

-- Imports
local Main = script.Parent.Parent
local Packages = Main.Parent.Packages
local Utility = require(Main.Utility)
local Pure = require(Main.Pure)
local Seam = require(Packages.Seam)

const FIGMA_UI_SHADOW_NAME = "FigmaUIShadow"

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

local function ShouldUseUIShadow(selectedInstance : Instance, data : {[string] : any}) : boolean
	if Pure.IsImageClass(selectedInstance) then
		return false
	end

	if data.Settings and data.Settings.UseUIShadows == false then
		return false
	end

	return Pure.HasMeaningfulShadow(data.Shadow)
end

local function ReadShadowOffset(shadow : {[string] : any}?) : Vector2
	local RawOffset = shadow and shadow.Offset

	if typeof(RawOffset) == "Vector2" then
		return RawOffset
	end

	if type(RawOffset) == "table" then
		return Vector2.new(
			tonumber(RawOffset.X or RawOffset.x) or 0,
			tonumber(RawOffset.Y or RawOffset.y) or 0
		)
	end

	return Vector2.new(0, 0)
end

local function ResolveShadowReferenceSize(selectedInstance : Instance, figmaSize : Vector2) : Vector2
	local AbsoluteSize = if selectedInstance:IsA("GuiObject") then selectedInstance.AbsoluteSize else Vector2.zero

	-- UIShadow multiplies scale by AbsoluteSize. Using AbsoluteSize as the
	-- denominator keeps rendered blur/offset/spread at full Figma pixels.
	-- Falling back to Figma Size only when layout has not resolved yet.
	if AbsoluteSize.X > 1 and AbsoluteSize.Y > 1 then
		return AbsoluteSize
	end

	return Vector2.new(math.max(figmaSize.X, 1), math.max(figmaSize.Y, 1))
end

local function ReadVector2Attribute(instance : Instance, attributeName : string, fallback : Vector2) : Vector2
	local Value = instance:GetAttribute(attributeName)

	if typeof(Value) == "Vector2" then
		return Value
	end

	return fallback
end

local function ReadNumberAttribute(instance : Instance, attributeName : string, fallback : number) : number
	local Value = instance:GetAttribute(attributeName)

	if type(Value) == "number" then
		return Value
	end

	return fallback
end

local function SyncUIShadow(selectedInstance : Instance, shadow : {[string] : any}?, figmaSize : Vector2, strokePixels : number, useUIShadow : boolean)
	local Existing = selectedInstance:FindFirstChild(FIGMA_UI_SHADOW_NAME)

	if not Existing or not Existing:IsA("UIShadow") then
		Existing = selectedInstance:FindFirstChildOfClass("UIShadow")
	end

	if not useUIShadow then
		if Existing then
			Existing:Destroy()
		end

		return
	end

	if not Existing then
		Existing = Instance.new("UIShadow")
		Existing.Name = FIGMA_UI_SHADOW_NAME
		Existing.Parent = selectedInstance
	end

	local SafeShadow = shadow or {}
	local Offset = ReadShadowOffset(SafeShadow)
	local Radius = tonumber(SafeShadow.Radius) or 0
	local Spread = tonumber(SafeShadow.Spread) or 0
	local ReferenceSize = ResolveShadowReferenceSize(selectedInstance, figmaSize)
	local SizeX = math.max(ReferenceSize.X, 1)
	local SizeY = math.max(ReferenceSize.Y, 1)
	local MinAxis = math.min(SizeX, SizeY)

	-- Figma drop shadows are cast from the stroked outer edge. Roblox UIShadow
	-- is cast from the GuiObject rect while UIStroke (Outer) sits outside that
	-- rect. Push the offset further in the same direction as Figma's offset by
	-- the outer stroke width (do not add +stroke to negative axes or left/up
	-- shadows collapse under the stroke).
	local OuterStroke = math.max(strokePixels, 0)
	local OffsetX = Offset.X + math.sign(Offset.X) * OuterStroke
	local OffsetY = Offset.Y + math.sign(Offset.Y) * OuterStroke

	Existing.Mode = Enum.ApplyShadowMode.Shape
	Existing.BlurRadius = UDim.new(Radius / MinAxis, 0)
	Existing.Offset = UDim2.fromScale(OffsetX / SizeX, OffsetY / SizeY)
	Existing.Spread = UDim2.fromScale(Spread / SizeX, Spread / SizeY)
	Existing.Color = SafeShadow.Color or Color3.new(0, 0, 0)
	Existing.Transparency = tonumber(SafeShadow.Transparency) or 0.5
	Existing.ShowBehindParent = false
	Existing.Enabled = true
end

function Applicator.ApplyChangesFromData(selectedInstance : Instance, data : {[string] : any})
	if not selectedInstance then
		return
	end

	local ExistingSize = ReadVector2Attribute(selectedInstance, "FigmaSize", Vector2.new(100, 100))
	local ExistingPosition = ReadVector2Attribute(selectedInstance, "FigmaPosition", Vector2.new(0, 0))
	local Size = Vector2.new(
		Utility.ToNumber(data.Size and data.Size.X, ExistingSize.X),
		Utility.ToNumber(data.Size and data.Size.Y, ExistingSize.Y)
	)

	local Position = Vector2.new(
		Utility.ToNumber(data.Position and data.Position.X, ExistingPosition.X),
		Utility.ToNumber(data.Position and data.Position.Y, ExistingPosition.Y)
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

	local Stroke = Utility.ToNumber(data.Stroke, ReadNumberAttribute(selectedInstance, "FigmaStrokeThickness", 0))
	local UseUIShadow = ShouldUseUIShadow(selectedInstance, data)
	local ShadowExpansion, ShadowOffset = GetShadowExpansionAndOffset(data.Shadow)

	-- UIShadow is visual-only, so do not inflate layout for native shadows.
	if UseUIShadow then
		ShadowExpansion = Vector2.new(0, 0)
	end

	local LayoutShadowOffset = if UseUIShadow then Vector2.new(0, 0) else ShadowOffset
	local CorrectedSize = Size + Vector2.new(Stroke * 2, Stroke * 2) + ShadowExpansion * 2 + LayoutShadowOffset
	local CorrectedPosition = Position - Vector2.new(Stroke, Stroke) - ShadowExpansion + LayoutShadowOffset / 2

	Seam.New(selectedInstance, {
		[Seam.Attribute("FigmaSize")] = Size,
		[Seam.Attribute("FigmaPosition")] = Position,
		[Seam.Attribute("FigmaShadowOffset")] = ShadowOffset,
		[Seam.Attribute("FigmaShadowRadius")] = data.Shadow and data.Shadow.Radius or 0,
		[Seam.Attribute("FigmaShadowSpread")] = data.Shadow and data.Shadow.Spread or 0,
		[Seam.Attribute("FigmaShadowTransparency")] = data.Shadow and data.Shadow.Transparency or 0.5,
	})

	local UsesLegacyXYPosition = data.PositionSource ~= "relativeTransform"
	local GeometrySize = Size
	local GeometryPosition = Position
	local Parent = selectedInstance.Parent

	if UsesLegacyXYPosition then
		GeometrySize = CorrectedSize
		GeometryPosition = CorrectedPosition

		if Parent then
			local ParentStroke = ReadNumberAttribute(Parent, "FigmaStrokeThickness", 0)

			if Parent:GetAttribute("FigmaStrokeThickness") ~= nil then
				local ParentStrokeOffset = ParentStroke - Stroke
				GeometrySize -= Vector2.new(ParentStrokeOffset, ParentStrokeOffset) * 2
				GeometryPosition += Vector2.new(ParentStrokeOffset, ParentStrokeOffset)
			end

			if Parent:GetAttribute("IsFigmaImportGroup") then
				GeometryPosition -= ReadVector2Attribute(Parent, "FigmaPosition", Vector2.zero)
			end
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

	-- Drop shadows paint outside the rect; clipping the host hides the offset.
	local ClipsDescendants = data.Settings and data.Settings.ClipDescendants ~= nil and data.Settings.ClipDescendants or selectedInstance.ClipsDescendants

	if UseUIShadow then
		ClipsDescendants = false
	end

	Seam.New(selectedInstance, {
		ClipsDescendants = ClipsDescendants,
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
	SyncUIShadow(selectedInstance, data.Shadow, Size, Stroke, UseUIShadow)

	Seam.New(selectedInstance, {
		[Seam.Attribute("FigmaStrokeThickness")] = Stroke,
	})

	Utility.CreateUndoMarkerEnd()
end

return Applicator
