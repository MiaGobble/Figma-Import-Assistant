local AppImportInterpreter = {}

-- Services
const HttpService = game:GetService("HttpService")

-- Imports
local Pure = require(script.Parent.Parent.Pure)

local function GetOpacityAndColor(child : {[string] : any}, gradient : {[string] : any}?) : (number, Color3)
	-- White base under UIGradient so ColorSequence multiplies cleanly.
	-- Stop alpha / fill opacity live on the gradient Transparency sequence.
	if Pure.HasGradient(gradient) then
		return 1, Color3.new(1, 1, 1)
	end

	local Color = Color3.fromRGB(255, 255, 255)
	local PrimaryFill = Pure.GetPrimaryFill(child.fills)

	if PrimaryFill and tostring(PrimaryFill.type or "") == "SOLID" and type(PrimaryFill.color) == "table" then
		local FillColor = PrimaryFill.color
		Color = Color3.new(FillColor.r or 1, FillColor.g or 1, FillColor.b or 1)
		local FillOpacity = tonumber(PrimaryFill.opacity) or 1
		local Alpha = tonumber(FillColor.a) or 1

		return FillOpacity * Alpha, Color
	end

	if PrimaryFill and tostring(PrimaryFill.type or ""):sub(1, 9) == "GRADIENT_" then
		-- Fully transparent gradient fill (not compiled): treat as no paint.
		return 0, Color
	end

	-- Figma `fills: []` / all invisible → transparent (same as pre-gradient import).
	if type(child.fills) == "table" then
		return 0, Color
	end

	return child.opacity or 1, Color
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

local function ReadShadowEffect(effect : {[string] : any}) : {[string] : any}
	local Offset = effect.offset or {}
	local EffectColor = effect.color or {}
	local Alpha = tonumber(effect.opacity) or tonumber(EffectColor.a) or 0.5

	return {
		Offset = Vector2.new(Offset.x or 0, Offset.y or 0),
		Radius = tonumber(effect.radius) or 0,
		Spread = tonumber(effect.spread) or 0,
		Color = Color3.new(EffectColor.r or 0, EffectColor.g or 0, EffectColor.b or 0),
		Transparency = 1 - Alpha,
	}
end

local function ReadShadowEffects(child : {[string] : any}, effectType : string) : {{[string] : any}}
	local Shadows = {}

	for _, effect in child.effects or {} do
		if effect.type == effectType and effect.visible ~= false then
			table.insert(Shadows, ReadShadowEffect(effect))
		end
	end

	-- Figma draws later effects on top. UIShadow ZIndex has to stay negative.
	for index, shadow in Shadows do
		shadow.ZIndex = index - #Shadows - 1
	end

	return Shadows
end

local function GetStrongestShadow(shadows : {{[string] : any}}) : {[string] : any}
	local Strongest = ReadShadowEffect({})
	local StrongestScore = -math.huge

	for _, shadow in shadows do
		local Score = shadow.Offset.Magnitude + shadow.Radius + shadow.Spread

		if Score > StrongestScore then
			Strongest = shadow
			StrongestScore = Score
		end
	end

	return Strongest
end

-- Without a fill, Figma casts inner shadows on the children, which UIShadow cannot do.
local function CompileInnerShadows(child : {[string] : any}, isText : boolean) : {{[string] : any}}
	if isText or not Pure.GetPrimaryFill(child.fills) then
		return {}
	end

	return ReadShadowEffects(child, "INNER_SHADOW")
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

local function ReadRecursive(parentTable : {any}) : {[string] : any}
	local ChildTable = {
		Root = {},
	}

	for index, child in parentTable do
		if not Pure.IsImportNode(child) then
			continue
		end

		local PositionX, PositionY, PositionSource = ReadPosition(child)
		local Rotation = ReadRotation(child)
		local RelativeTransform = ReadRelativeTransform(child)
		local Gradient = Pure.CompileGradientFromFill(Pure.GetPrimaryFill(child.fills))
		local Opacity, Color = GetOpacityAndColor(child, Gradient)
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
		local DropShadows = ReadShadowEffects(child, "DROP_SHADOW")
		local IsGroup = child.type == "GROUP"
		local HasAutoLayout = Pure.HasAutoLayoutMode(LayoutMode)
		local HasStroke = Pure.HasVisibleStroke(child)
		local StrokeWeight = Pure.GetStrokeWeight(child)

		-- Free form leftover spacing/padding must not become UIListLayout gaps.
		if not HasAutoLayout then
			ItemSpacing = 0
			PaddingLeft = 0
			PaddingRight = 0
			PaddingTop = 0
			PaddingBottom = 0
			LayoutWrap = nil
			PrimaryAxisSizingMode = nil
			CounterAxisSizingMode = nil
			PrimaryAxisAlignItems = nil
			CounterAxisAlignItems = nil
		end

		if IsGroup then
			Opacity = 0
			HasStroke = false
			StrokeWeight = 0
		end

		local IsVectorShape = Pure.IsVectorShapeType(child.type) or child.vectorShape == true
		local StrokeAlign = if type(child.strokeAlign) == "string" then child.strokeAlign else "CENTER"

		-- Vectors: keep position/rotation on a clean relativeTransform (no size changes).
		if IsVectorShape then
			if PositionX == nil then
				PositionX = tonumber(child.x) or 0
			end

			if PositionY == nil then
				PositionY = tonumber(child.y) or 0
			end

			RelativeTransform = Pure.NormalizeVectorTransform(PositionX, PositionY, -Rotation)
			PositionSource = "relativeTransform"
		end

		local RenderBounds = child.renderBounds or child.RenderBounds
		local RenderSize = nil
		local RenderInset = nil

		if type(RenderBounds) == "table" then
			local RenderWidth = tonumber(RenderBounds.width or RenderBounds.Width)
			local RenderHeight = tonumber(RenderBounds.height or RenderBounds.Height)

			if RenderWidth and RenderWidth > 0 and RenderHeight and RenderHeight > 0 then
				RenderSize = {
					X = RenderWidth,
					Y = RenderHeight,
				}
				RenderInset = {
					X = tonumber(RenderBounds.insetX or RenderBounds.InsetX) or 0,
					Y = tonumber(RenderBounds.insetY or RenderBounds.InsetY) or 0,
				}
			end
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
			RenderSize = RenderSize,
			RenderInset = RenderInset,

			Rotation = Rotation,

			LayoutOrder = index,

			AnchorPoint = {
				X = if IsVectorShape then 0.5 else 0,
				Y = if IsVectorShape then 0.5 else 0,
			},

			Name = child.name or "AUTOIMPORT",
			Image = Pure.FormatRbxAssetId(child.imageAssetId or child.Image or child.image),
			Stroke = StrokeWeight,
			StrokeAlign = StrokeAlign,
			Oblique = 0,
			IsGroup = IsGroup,
			IsText = IsText,
			IsVectorShape = IsVectorShape,
			HasAutoLayout = HasAutoLayout,
			HasStroke = HasStroke,
			RawType = child.type,
			Text = TextData.characters or child.characters or "",
			TextSize = TextData.fontSize or child.fontSize or 14,
			TextLineHeight = Pure.GetLineHeightPixels(TextData.lineHeight, TextData.fontSize or 14),
			TextColor = Color,
			TextFontFamily = TextFontFamily,
			TextFontStyle = TextFontStyle,
			TextAlignHorizontal = TextData.textAlignHorizontal or child.textAlignHorizontal,
			TextAlignVertical = TextData.textAlignVertical or child.textAlignVertical,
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
			CornerRadii = Pure.CompileCornerRadii(child.cornerRadii, child.cornerRadius or 0),
			Shadow = GetStrongestShadow(DropShadows),
			DropShadows = DropShadows,
			InnerShadows = CompileInnerShadows(child, IsText),
			Gradient = Gradient,

			-- Unique data from import
			Type = "ImageLabel",
		}

		if child.children then
			Interpretation.Children = ReadRecursive(child.children)
		else
			Interpretation.Children = {
				Root = {},
			}
		end

		table.insert(ChildTable.Root, Interpretation)
	end

	return ChildTable
end

local function NormalizeImportJson(jsonData : string) : string
	local Trimmed = jsonData:match("^%s*(.-)%s*$") or jsonData
	local Fenced = Trimmed:match("^```[Jj][Ss][Oo][Nn]%s*\r?\n?(.-)\r?\n?```$")
		or Trimmed:match("^```%s*\r?\n?(.-)\r?\n?```$")

	return Fenced or Trimmed
end

function AppImportInterpreter.InterpretJSONData(jsonData : string) : {[string] : any}
	local Data = HttpService:JSONDecode(NormalizeImportJson(jsonData))
	local Nodes = Pure.ExtractImportNodes(Data)

	if #Nodes == 0 then
		error("Import JSON has no Figma nodes. Export a selection from the Figma plugin and paste the full JSON (must include a nodes array).")
	end

	return ReadRecursive(Nodes)
end

function AppImportInterpreter.GetActionsFromName(name : string) : ({[string] : boolean}, string)
	return Pure.GetActionsFromName(name)
end

return AppImportInterpreter
