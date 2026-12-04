local AppImportInterpreter = {}

-- Services
const HttpService = game:GetService("HttpService")

-- Imports
local Pure = require(script.Parent.Parent.Pure)

local function InferModeFromPayload(payload : any) : string?
	if type(payload) ~= "table" then
		return nil
	end

	local Meta = payload.meta or payload.Meta

	if type(Meta) == "table" then
		local MetaMode = Meta.mode or Meta.Mode

		if type(MetaMode) == "string" then
			return MetaMode
		end
	end

	local Nodes = payload.nodes or payload.Nodes or payload.Root

	if type(Nodes) == "table" then
		local FirstNode = Nodes[1]

		if type(FirstNode) == "table" and type(FirstNode.mode) == "string" then
			return FirstNode.mode
		end
	elseif type(payload[1]) == "table" and type(payload[1].mode) == "string" then
		return payload[1].mode
	end

	return nil
end

local function GetOpacityAndColor(child : {[string] : any}) : (number, Color3)
	local Opacity = child.opacity or 1
	local Color = Color3.fromRGB(255, 255, 255)

	if child.fills then
		Opacity = 0

		for _, fill in child.fills do
			if fill.type == "SOLID" then
				Color = Color3.fromRGB(fill.color.r * 255, fill.color.g * 255, fill.color.b * 255)
			end

			Opacity += fill.opacity
		end
	end

	return Opacity, Color
end

local function GetStrokeColor(child : {[string] : any}) : Color3
	local Strokes = child.strokes
	local StrokeColor = Color3.fromRGB(255, 255, 255)

	if type(Strokes) ~= "table" then
		return StrokeColor
	end

	for _, stroke in Strokes do
		if stroke.type == "SOLID" and stroke.color then
			StrokeColor = Color3.fromRGB(stroke.color.r * 255, stroke.color.g * 255, stroke.color.b * 255)
			break
		end
	end

	return StrokeColor
end

local function CompileShadowData(child : {[string] : any}) : {[string] : any}
	local ShadowData = {}

	if child.effects then
		for _, effect in child.effects do
			if effect.type == "DROP_SHADOW" then
				if effect.visible == false then
					continue
				end

				table.insert(ShadowData, {
					Offset = Vector2.new(effect.offset.x, effect.offset.y),
					Radius = effect.radius,
					Spread = effect.spread,
				})
			end
		end
	end

	local MaxOffset = Vector2.new(0, 0)
	local MaxRadius = 0
	local MaxSpread = 0

	for _, shadow in ShadowData do
		if shadow.Offset.Magnitude > MaxOffset.Magnitude then
			MaxOffset = shadow.Offset
		end

		if shadow.Radius > MaxRadius then
			MaxRadius = shadow.Radius
		end

		if shadow.Spread > MaxSpread then
			MaxSpread = shadow.Spread
		end
	end

	return {
		Offset = MaxOffset,
		Radius = MaxRadius,
		Spread = MaxSpread,
	}
end

local function ReadRelativeTransform(child : {[string] : any}) : {{number}}?
	local RelativeTransform = child.relativeTransform or child.RelativeTransform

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

	return {
		{A, C, X},
		{B, D, Y},
	}
end

local function ReadPosition(child : {[string] : any}) : (number?, number?, string)
	local RelativeTransform = ReadRelativeTransform(child)

	if type(RelativeTransform) == "table" then
		local Row1 = RelativeTransform[1]
		local Row2 = RelativeTransform[2]

		if type(Row1) == "table" and type(Row2) == "table" then
			local X = tonumber(Row1[3])
			local Y = tonumber(Row2[3])

			if X ~= nil and Y ~= nil then
				return X, Y, "relativeTransform"
			end
		end
	end

	return child.x, child.y, "legacyXY"
end

local function ReadRotation(child : {[string] : any}) : number
	local RelativeTransform = ReadRelativeTransform(child)

	if type(RelativeTransform) == "table" then
		local Row1 = RelativeTransform[1]
		local Row2 = RelativeTransform[2]

		if type(Row1) == "table" and type(Row2) == "table" then
			local A = tonumber(Row1[1])
			local C = tonumber(Row2[1])

			if A ~= nil and C ~= nil then
				return -math.deg(math.atan2(C, A))
			end
		end
	end

	return -(child.rotation or 0)
end

local function ReadRecursive(parentTable : {any}, mode : string) : {[string] : any}
	local ChildTable = {
		Root = {},
	}

	for index, child in parentTable do
		local PositionX, PositionY, PositionSource = ReadPosition(child)
		local Rotation = ReadRotation(child)
		local RelativeTransform = ReadRelativeTransform(child)
		local Opacity, Color = GetOpacityAndColor(child)
		local StrokeColor = GetStrokeColor(child)

		local TextData = child.text or {}
		local FontData = TextData.fontName or child.fontName or {}
		local TextFontFamily = nil
		local TextFontStyle = nil

		if type(FontData) == "table" then
			TextFontFamily = FontData.family
			TextFontStyle = FontData.style
		elseif type(FontData) == "string" then
			TextFontFamily = FontData
			TextFontStyle = "Regular"
		end

		local AutoLayoutData = child.autoLayout or {}
		local LayoutMode = AutoLayoutData.layoutMode or child.layoutMode
		local LayoutWrap = AutoLayoutData.layoutWrap or child.layoutWrap
		local ItemSpacing = AutoLayoutData.itemSpacing or child.itemSpacing
		local PaddingLeft = AutoLayoutData.paddingLeft or child.paddingLeft
		local PaddingRight = AutoLayoutData.paddingRight or child.paddingRight
		local PaddingTop = AutoLayoutData.paddingTop or child.paddingTop
		local PaddingBottom = AutoLayoutData.paddingBottom or child.paddingBottom
		local PrimaryAxisSizingMode = AutoLayoutData.primaryAxisSizingMode
		local CounterAxisSizingMode = AutoLayoutData.counterAxisSizingMode
		local PrimaryAxisAlignItems = AutoLayoutData.primaryAxisAlignItems
		local CounterAxisAlignItems = AutoLayoutData.counterAxisAlignItems

		local IsText = child.type == "TEXT"
		local IsGroup = child.type == "GROUP"
		local HasAutoLayout = LayoutMode ~= nil and LayoutMode ~= "NONE"
		local HasStroke = Pure.HasVisibleStroke(child)
		local StrokeWeight = Pure.GetStrokeWeight(child)

		local DefaultType = "ImageLabel"

		if mode ~= "opportunistic" and IsGroup then
			DefaultType = "Frame"
		end

		if IsGroup then
			Opacity = 0
			HasStroke = false
			StrokeWeight = 0
		end

		local Interpretation = {
			Size = {
				X = child.width,
				Y = child.height,
			},

			Position = {
				X = PositionX,
				Y = PositionY,
			},

			PositionSource = PositionSource,
			RelativeTransform = RelativeTransform,

			Rotation = Rotation,

			LayoutOrder = index,

			AnchorPoint = {
				X = 0,
				Y = 0,
			},

			Name = child.name or "AUTOIMPORT",
			Image = "",
			Stroke = StrokeWeight,
			Oblique = 0,
			IsGroup = IsGroup,
			IsText = IsText,
			HasAutoLayout = HasAutoLayout,
			HasStroke = HasStroke,
			RawType = child.type,
			Text = TextData.characters or child.characters or "",
			TextSize = TextData.fontSize or child.fontSize or 14,
			TextColor = Color,
			TextFontFamily = TextFontFamily,
			TextFontStyle = TextFontStyle,
			StrokeColor = StrokeColor,
			LayoutMode = LayoutMode,
			LayoutWrap = LayoutWrap,
			LayoutPadding = PaddingLeft or 0,
			LayoutPaddingLeft = PaddingLeft or 0,
			LayoutPaddingRight = PaddingRight or 0,
			LayoutPaddingTop = PaddingTop or 0,
			LayoutPaddingBottom = PaddingBottom or 0,
			LayoutSpacing = ItemSpacing or 0,
			PrimaryAxisSizingMode = PrimaryAxisSizingMode,
			CounterAxisSizingMode = CounterAxisSizingMode,
			PrimaryAxisAlignItems = PrimaryAxisAlignItems,
			CounterAxisAlignItems = CounterAxisAlignItems,
			Settings = {
				IsAspectRatioConstrained = true,
				ClipDescendants = true,
			},
			Opacity = Opacity or 1,
			Color = Color or Color3.fromRGB(255, 255, 255),
			CornerRadius = child.cornerRadius or 0,
			Shadow = CompileShadowData(child),

			-- Unique data from import
			Type = DefaultType,
		}

		if child.children then
			Interpretation.Children = ReadRecursive(child.children, mode)
		else
			Interpretation.Children = {}
		end

		table.insert(ChildTable.Root, Interpretation)
	end

	return ChildTable
end

function AppImportInterpreter.InterpretJSONData(jsonData : string, mode : string?) : {[string] : any}
	local Data = HttpService:JSONDecode(jsonData)
	local PayloadMode = InferModeFromPayload(Data)
	local ResolvedMode = Pure.ResolveImportMode(PayloadMode or mode)

	local Nodes = Data

	if type(Data) == "table" then
		Nodes = Data.nodes or Data.Nodes or Data.Root or Data
	end

	local Interpretation = ReadRecursive(Nodes, ResolvedMode)
	Interpretation.Mode = ResolvedMode

	return Interpretation
end

function AppImportInterpreter.GetActionsFromName(name : string) : ({[string] : boolean}, string)
	return Pure.GetActionsFromName(name)
end

return AppImportInterpreter
