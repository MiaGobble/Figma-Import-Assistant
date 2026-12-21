local Applicator = {}

-- Imports
local Main = script.Parent.Parent
local Packages = Main.Parent.Packages
local Utility = require(Main.Utility)
local Pure = require(Main.Pure)
local Seam = require(Packages.Seam)

const FIGMA_UI_SHADOW_NAME = "FigmaUIShadow"
const FIGMA_EXTRA_SHADOW_NAME = "FigmaExtraShadow"
const FIGMA_INNER_SHADOW_NAME = "FigmaInnerShadow"
const TEXT_X_DIRECTION = {
	[Enum.TextXAlignment.Left] = -1,
	[Enum.TextXAlignment.Center] = 0,
	[Enum.TextXAlignment.Right] = 1,
}
const TEXT_Y_DIRECTION = {
	[Enum.TextYAlignment.Top] = -1,
	[Enum.TextYAlignment.Center] = 0,
	[Enum.TextYAlignment.Bottom] = 1,
}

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

-- Uniform blur/spread padding around the content rect, plus the drop offset.
local function GetShadowExpansionAndOffset(shadow : {[string] : any}?) : (Vector2, Vector2)
	local SafeShadow = shadow or {}
	local Offset = ReadShadowOffset(SafeShadow)
	local Radius = tonumber(SafeShadow.Radius) or 0
	local Spread = tonumber(SafeShadow.Spread) or 0
	local Expansion = Vector2.new(Radius + Spread, Radius + Spread)

	return Expansion, Offset
end

-- Baked image shadows (and stroke) sit outside Figma's content size. Expand the
-- host so the PNG/glow is not clipped, then inset children back into content space.
local function GetLayoutInflation(size : Vector2, stroke : number, shadowExpansion : Vector2, shadowOffset : Vector2) : (Vector2, Vector2)
	local OffsetAbs = Vector2.new(math.abs(shadowOffset.X), math.abs(shadowOffset.Y))
	local CorrectedSize = size + Vector2.new(stroke * 2, stroke * 2) + shadowExpansion * 2 + OffsetAbs
	local ContentInset = Vector2.new(stroke, stroke) + shadowExpansion - shadowOffset / 2

	return CorrectedSize, ContentInset
end

-- Prefer Figma absoluteRenderBounds (matches exportAsync PNG) over blur estimates.
local function GetRenderBoundsInflation(data : {[string] : any}, contentSize : Vector2) : (Vector2?, Vector2?)
	local RenderSize = data.RenderSize
	local RenderInset = data.RenderInset

	if type(RenderSize) ~= "table" then
		return nil, nil
	end

	local Width = tonumber(RenderSize.X)
	local Height = tonumber(RenderSize.Y)

	if not Width or Width <= 0 or not Height or Height <= 0 then
		return nil, nil
	end

	-- Ignore bogus bounds that are smaller than the content box.
	if Width + 0.5 < contentSize.X or Height + 0.5 < contentSize.Y then
		return nil, nil
	end

	local InsetX = 0
	local InsetY = 0

	if type(RenderInset) == "table" then
		InsetX = tonumber(RenderInset.X) or 0
		InsetY = tonumber(RenderInset.Y) or 0
	else
		InsetX = (Width - contentSize.X) / 2
		InsetY = (Height - contentSize.Y) / 2
	end

	return Vector2.new(Width, Height), Vector2.new(InsetX, InsetY)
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

	-- Auto-layout padding is authored against content size, not shadow-expanded layout size.
	local ContentSize = ReadVector2Attribute(Parent, "FigmaCanvasSize", ReadVector2Attribute(Parent, "FigmaSize", ParentSize))
	local PaddingBox = Vector2.new(
		math.max(1, ContentSize.X - PaddingLeft - PaddingRight),
		math.max(1, ContentSize.Y - PaddingTop - PaddingBottom)
	)

	if ParentSize.X <= 0 or ParentSize.Y <= 0 or ContentSize.X <= 0 or ContentSize.Y <= 0 then
		return PaddingBox
	end

	-- Map content-space padding box into layout-space so children still fill correctly.
	return Vector2.new(
		PaddingBox.X * (ParentSize.X / ContentSize.X),
		PaddingBox.Y * (ParentSize.Y / ContentSize.Y)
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

local function FindDropShadow(instance : Instance) : UIShadow?
	local Named = instance:FindFirstChild(FIGMA_UI_SHADOW_NAME)

	if Named and Named:IsA("UIShadow") then
		return Named
	end

	for _, child in instance:GetChildren() do
		if child:IsA("UIShadow") and not child.Inset then
			return child
		end
	end

	return nil
end

-- Figma casts inner shadows from the outside of the stroke, so the stroke hides
-- part of them. Pulling the spread in by the stroke does the same here.
local function CreateInnerShadows(parent : Instance, shadows : {{[string] : any}}, figmaSize : Vector2, outerStroke : number)
	for _, shadow in shadows do
		if not Pure.HasMeaningfulShadow(shadow) then
			continue
		end

		local Spread = (shadow.Spread - outerStroke) * 2

		local InnerShadow = Instance.new("UIShadow")
		InnerShadow.Name = FIGMA_INNER_SHADOW_NAME
		InnerShadow.Inset = true
		InnerShadow.BlurRadius = UDim.new(Pure.ToShapeBlur(shadow.Radius) / math.min(figmaSize.X, figmaSize.Y), 0)
		InnerShadow.Offset = UDim2.fromScale(shadow.Offset.X / figmaSize.X, shadow.Offset.Y / figmaSize.Y)
		InnerShadow.Spread = UDim2.fromScale(Spread / figmaSize.X, Spread / figmaSize.Y)
		InnerShadow.Color = shadow.Color
		InnerShadow.Transparency = shadow.Transparency
		InnerShadow.ZIndex = shadow.ZIndex
		InnerShadow.Parent = parent
	end
end

-- A wide blur melts letters into a soft block, which a Shape shadow can draw at any radius.
local function ApplyTextGlow(shadow : UIShadow, label : TextLabel, figmaSize : Vector2, blurRadius : number)
	local Padding = label:FindFirstChildOfClass("UIPadding")
	local PaddingTop = if Padding then Padding.PaddingTop.Scale * figmaSize.Y else 0
	local PaddingBottom = if Padding then Padding.PaddingBottom.Scale * figmaSize.Y else 0
	local TextAreaY = figmaSize.Y - PaddingTop - PaddingBottom
	local TextSize = label.TextSize
	local Bounds

	if label.TextScaled then
		Bounds, TextSize = Utility.GetScaledTextBounds(label, Vector2.new(figmaSize.X, TextAreaY))
	else
		Bounds = Utility.GetTextBounds(label, TextSize, if label.TextWrapped then figmaSize.X else 0)
	end

	if not Bounds then
		return
	end

	local Ink = Pure.GetTextInk(Bounds.Y / TextSize, TextSize, label.LineHeight, label.FontFace.Weight.Value)
	local ShapeBlur = Pure.ToShapeBlur(blurRadius)
	local Opacity = math.min(Ink.Coverage * Pure.GetThinShadowGain(ShapeBlur, Ink.Height), 1)
	local AlignX = TEXT_X_DIRECTION[label.TextXAlignment] * (figmaSize.X - Bounds.X) / 2
	local AlignY = TEXT_Y_DIRECTION[label.TextYAlignment] * (TextAreaY - Ink.BlockHeight) / 2 + (PaddingTop - PaddingBottom) / 2

	shadow.Mode = Enum.ApplyShadowMode.Shape
	shadow.ShowBehindParent = true
	shadow.BlurRadius = UDim.new(ShapeBlur / math.min(figmaSize.X, figmaSize.Y), 0)
	shadow.Offset += UDim2.fromScale(AlignX / figmaSize.X, AlignY / figmaSize.Y)
	shadow.Spread = UDim2.fromScale(Bounds.X / figmaSize.X - 1, Ink.Height / figmaSize.Y - 1)
	shadow.Transparency = 1 - (1 - shadow.Transparency) * Opacity
end

local function StyleDropShadow(uiShadow : UIShadow, shadow : {[string] : any}, figmaSize : Vector2, strokePixels : number)
	local Host = uiShadow.Parent :: Instance
	local Offset = ReadShadowOffset(shadow)
	local Radius = tonumber(shadow.Radius) or 0
	local Spread = tonumber(shadow.Spread) or 0
	-- Scale against the host's Figma size, like Size/Position, so the shadow
	-- shrinks and grows with the element instead of staying at fixed pixels.
	local SizeX = math.max(figmaSize.X, 1)
	local SizeY = math.max(figmaSize.Y, 1)
	local MinAxis = math.min(SizeX, SizeY)

	-- Figma drop shadows are cast from the stroked outer edge. Roblox UIShadow
	-- is cast from the GuiObject rect while UIStroke (Outer) sits outside that
	-- rect. Push the offset further in the same direction as Figma's offset by
	-- the outer stroke width (do not add +stroke to negative axes or left/up
	-- shadows collapse under the stroke).
	local OuterStroke = math.max(strokePixels, 0)
	local OffsetX = Offset.X + math.sign(Offset.X) * OuterStroke
	local OffsetY = Offset.Y + math.sign(Offset.Y) * OuterStroke
	local IsText = Host:IsA("TextLabel") or Host:IsA("TextButton") or Host:IsA("TextBox")

	uiShadow.Mode = if IsText then Enum.ApplyShadowMode.Text else Enum.ApplyShadowMode.Shape
	uiShadow.BlurRadius = UDim.new((if IsText then Pure.ToTextBlur(Radius) else Pure.ToShapeBlur(Radius)) / MinAxis, 0)
	uiShadow.Offset = UDim2.fromScale(OffsetX / SizeX, OffsetY / SizeY)
	-- Figma spread is per side; UIShadow spread is the total size change.
	uiShadow.Spread = UDim2.fromScale(Spread * 2 / SizeX, Spread * 2 / SizeY)
	uiShadow.Color = shadow.Color or uiShadow.Color
	uiShadow.Transparency = tonumber(shadow.Transparency) or 0.5
	uiShadow.ZIndex = shadow.ZIndex or uiShadow.ZIndex
	uiShadow.ShowBehindParent = false
	uiShadow.Enabled = true

	if IsText and Pure.IsBlurTooWideForText(Radius, (Host :: TextLabel).TextSize) then
		ApplyTextGlow(uiShadow, Host :: TextLabel, Vector2.new(SizeX, SizeY), Radius)
	end
end

local function RemoveDropShadows(instance : Instance)
	for _, child in instance:GetChildren() do
		if child:IsA("UIShadow") and not child.Inset then
			child:Destroy()
		end
	end
end

-- data.Shadow is the one the editor fields change. data.DropShadows only comes with imports.
local function SyncDropShadows(selectedInstance : Instance, data : {[string] : any}, figmaSize : Vector2, strokePixels : number)
	local Primary = FindDropShadow(selectedInstance)

	if not Primary then
		Primary = Instance.new("UIShadow")
		Primary.Name = FIGMA_UI_SHADOW_NAME
		Primary.Parent = selectedInstance
	end

	StyleDropShadow(Primary, data.Shadow, figmaSize, strokePixels)

	for _, shadow in data.DropShadows or {} do
		if shadow == data.Shadow or not Pure.HasMeaningfulShadow(shadow) then
			continue
		end

		local Extra = Instance.new("UIShadow")
		Extra.Name = FIGMA_EXTRA_SHADOW_NAME
		Extra.Parent = selectedInstance
		StyleDropShadow(Extra, shadow, figmaSize, strokePixels)
	end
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
	local IsImageHost = Pure.IsImageClass(selectedInstance)
	local Rotation = Utility.ToNumber(data.Rotation, selectedInstance.Rotation)
	local A, B, C, D, X, Y = ReadRelativeTransformComponents(data)

	-- absoluteRenderBounds is axis-aligned in page space. Only safe when the
	-- ImageLabel is not also rotated (exportAsync already bakes rotation into the PNG).
	local IsAxisAlignedImage = IsImageHost and math.abs(Rotation) < 0.5

	-- Frames with UIStroke/UIShadow keep Figma width/height as-is (effects draw outside).
	-- Image PNGs bake stroke+shadow; size to absoluteRenderBounds (or estimate).
	local CorrectedSize = Size
	local ContentInset = Vector2.zero
	local UseBakedRenderBounds = false

	if IsImageHost then
		local RenderSize, RenderInset = GetRenderBoundsInflation(data, Size)

		if IsAxisAlignedImage and RenderSize and RenderInset then
			CorrectedSize = RenderSize
			ContentInset = RenderInset
			UseBakedRenderBounds = true
			Rotation = 0
		elseif Pure.HasMeaningfulShadow(data.Shadow) or Stroke > 0 then
			CorrectedSize, ContentInset = GetLayoutInflation(Size, Stroke, ShadowExpansion, ShadowOffset)
		end
	elseif not UseUIShadow then
		-- Legacy non-image path: inflate for property-field shadows / baked stroke.
		CorrectedSize, ContentInset = GetLayoutInflation(Size, Stroke, ShadowExpansion, ShadowOffset)
	end

	-- Parent image inflation: shift this child into the parent's content box.
	local Parent = selectedInstance.Parent
	local ParentContentInset = Vector2.zero

	if Parent then
		ParentContentInset = ReadVector2Attribute(Parent, "FigmaContentInset", Vector2.zero)
	end

	local ContentPosition = Position + ParentContentInset
	local CorrectedPosition = ContentPosition - ContentInset

	Seam.New(selectedInstance, {
		[Seam.Attribute("FigmaSize")] = Size,
		[Seam.Attribute("FigmaLayoutSize")] = CorrectedSize,
		[Seam.Attribute("FigmaContentInset")] = ContentInset,
		[Seam.Attribute("FigmaPosition")] = Position,
		[Seam.Attribute("FigmaShadowOffset")] = ShadowOffset,
		[Seam.Attribute("FigmaShadowRadius")] = data.Shadow and data.Shadow.Radius or 0,
		[Seam.Attribute("FigmaShadowSpread")] = data.Shadow and data.Shadow.Spread or 0,
		[Seam.Attribute("FigmaShadowTransparency")] = data.Shadow and data.Shadow.Transparency or 0.5,
	})

	local GeometrySize = CorrectedSize
	local GeometryPosition = CorrectedPosition

	if data.PositionSource ~= "relativeTransform" and Parent then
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

	local FinalPositionWithAnchor = nil
	local AnchorOffsetPixels = Vector2.new(GeometrySize.X * AnchorPoint.X, GeometrySize.Y * AnchorPoint.Y)

	if data.PositionSource == "relativeTransform" and A ~= nil then
		-- relativeTransform translation is the content top-left; move to expanded top-left.
		local TopLeft = Vector2.new(X, Y) + ParentContentInset - ContentInset

		if UseBakedRenderBounds then
			-- PNG is axis-aligned; ignore matrix rotation (already baked into pixels).
			FinalPositionWithAnchor = TopLeft + AnchorOffsetPixels
		else
			FinalPositionWithAnchor = Vector2.new(
				TopLeft.X + A * AnchorOffsetPixels.X + C * AnchorOffsetPixels.Y,
				TopLeft.Y + B * AnchorOffsetPixels.X + D * AnchorOffsetPixels.Y
			)
		end
	else
		FinalPositionWithAnchor = GeometryPosition + RotateVector(AnchorOffsetPixels, Rotation)
	end

	local ParentContextSize = GetContextualParentSizeForChild(selectedInstance)
	local ScaledSize = UDim2.fromScale(GeometrySize.X / ParentContextSize.X, GeometrySize.Y / ParentContextSize.Y)
	local ScaledPosition = Utility.ConvertToContextualScale(selectedInstance, FinalPositionWithAnchor)

	-- Drop shadows paint outside the rect; clipping the host hides the offset.
	local ClipsDescendants = data.Settings and data.Settings.ClipDescendants ~= nil and data.Settings.ClipDescendants or selectedInstance.ClipsDescendants

	if UseUIShadow or (Pure.IsImageClass(selectedInstance) and Pure.HasMeaningfulShadow(data.Shadow)) then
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

	if UseUIShadow then
		SyncDropShadows(selectedInstance, data, GeometrySize, Stroke)
	else
		RemoveDropShadows(selectedInstance)
	end

	if data.InnerShadows and data.Settings.UseUIShadows and not IsImageHost then
		CreateInnerShadows(selectedInstance, data.InnerShadows, GeometrySize, Pure.GetOuterStroke(Stroke, data.StrokeAlign))
	end

	Seam.New(selectedInstance, {
		[Seam.Attribute("FigmaStrokeThickness")] = Stroke,
	})

	Utility.CreateUndoMarkerEnd()
end

return Applicator
