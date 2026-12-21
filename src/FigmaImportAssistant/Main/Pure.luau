local Pure = {}

-- Constants
const TAG_ACTIONS = {
	GROUP = "BreakAfter",
	IGNORE = "Continue",
	TEXTURE = "Continue",
	INDEPENDENT = "Independent",
	FIT = "Fit",
	NO_CLIP = "NoClip",
	TEXT = "ClassTextLabel",
	TYPE_IMAGE = "ClassImageLabel",
	TYPE_BUTTON = "ClassImageButton",
	TYPE_FRAME = "ClassFrame",
	TYPE_SCROLLING_FRAME = "ClassScrollingFrame",
}
const FALLBACK_FONT_FAMILY = "BuilderSans"
const FONT_FAMILY_ALIASES = {
	antique = "RomanAntique",
	arcade = "PressStart2P",
	bodoni = "AccanthisADFStd",
	cartoon = "ComicNeueAngular",
	code = "Inconsolata",
	comicneue = "ComicNeueAngular",
	fantasy = "Balthazar",
	fredoka = "FredokaOne",
	garamond = "Guru",
	gotham = "GothamSSm",
	highway = "HighwayGothic",
	inter = "BuilderSans",
	legacy = "Arial",
	scifi = "Zekton",
}
const TEXT_Y_FRACTION = {
	Top = 0,
	Center = 0.5,
	Bottom = 1,
}
const TEXT_BLUR_LIMIT = 0.25
const SHAPE_BLUR_SCALE = 0.86
const TEXT_BLUR_SCALE = 0.3
const CAP_HEIGHT_RATIO = 0.56
const INK_PER_WEIGHT = 0.00054
const BASE_INK = 0.014
const THIN_SHADOW_LOSS = 0.27
const EDGE_TOLERANCE = 1
const SCROLL_TOLERANCE = 0.01

function Pure.ToNumber(value : unknown, fallback : number) : number
	local Number = tonumber(value)

	if Number == nil then
		return fallback
	end

	return Number
end

function Pure.GetDictionaryLength(dictionary : {[any] : any}) : number
	local Count = 0

	for _ in dictionary do
		Count += 1
	end

	return Count
end

function Pure.GetActionsFromName(name : string) : ({[string] : boolean}, string)
	local RawTags = name:split("@")
	local BaseName = RawTags[1]
	local Actions = {}

	for index, tag in RawTags do
		if index > 1 and TAG_ACTIONS[tag] then
			Actions[TAG_ACTIONS[tag]] = true
		end
	end

	return Actions, BaseName
end

-- Figma geometry nodes that import as raster ImageLabels (not Frames).
function Pure.IsVectorShapeType(rawType : unknown) : boolean
	local Raw = tostring(rawType or ""):upper()

	return Raw == "RECTANGLE"
		or Raw == "ELLIPSE"
		or Raw == "VECTOR"
		or Raw == "BOOLEAN_OPERATION"
		or Raw == "STAR"
		or Raw == "LINE"
		or Raw == "POLYGON"
end

-- Rebuild a clean relativeTransform from translation + rotation (degrees, Figma sense).
function Pure.NormalizeVectorTransform(x : number, y : number, rotationDegrees : number) : {{number}}
	local Rad = math.rad(tonumber(rotationDegrees) or 0)
	local Cos = math.cos(Rad)
	local Sin = math.sin(Rad)
	local X = tonumber(x) or 0
	local Y = tonumber(y) or 0

	return {
		{Cos, -Sin, X},
		{Sin, Cos, Y},
	}
end

-- Figma places a group's children relative to the frame around the group. Returns the
-- child's transform relative to the group itself.
function Pure.ToGroupSpace(groupTransform : {{number}}, childTransform : {{number}}) : {{number}}
	local A, C, X = table.unpack(groupTransform[1])
	local B, D, Y = table.unpack(groupTransform[2])
	local Determinant = A * D - B * C

	if Determinant == 0 then
		return childTransform
	end

	local Row1 = {}
	local Row2 = {}

	for column = 1, 3 do
		local Top = childTransform[1][column] - if column == 3 then X else 0
		local Bottom = childTransform[2][column] - if column == 3 then Y else 0

		Row1[column] = (D * Top - C * Bottom) / Determinant
		Row2[column] = (A * Bottom - B * Top) / Determinant
	end

	return {Row1, Row2}
end

-- Returns a node's edges inside its parent, counting rotation.
function Pure.GetNodeBounds(node : {[string] : any}) : {[string] : number}
	local Width = tonumber(node.Size.X) or 0
	local Height = tonumber(node.Size.Y) or 0
	local X = tonumber(node.Position.X) or 0
	local Y = tonumber(node.Position.Y) or 0
	local Transform = node.RelativeTransform or {{1, 0, X}, {0, 1, Y}}
	local Row1 = Transform[1]
	local Row2 = Transform[2]

	return {
		Left = Row1[3] + math.min(Row1[1] * Width, 0) + math.min(Row1[2] * Height, 0),
		Right = Row1[3] + math.max(Row1[1] * Width, 0) + math.max(Row1[2] * Height, 0),
		Top = Row2[3] + math.min(Row2[1] * Width, 0) + math.min(Row2[2] * Height, 0),
		Bottom = Row2[3] + math.max(Row2[1] * Width, 0) + math.max(Row2[2] * Height, 0),
	}
end

function Pure.IsOverflowing(host : {[string] : any}, node : {[string] : any}) : boolean
	local Bounds = Pure.GetNodeBounds(node)

	return Bounds.Left < -EDGE_TOLERANCE
		or Bounds.Top < -EDGE_TOLERANCE
		or Bounds.Right > host.Size.X + EDGE_TOLERANCE
		or Bounds.Bottom > host.Size.Y + EDGE_TOLERANCE
end

-- Rounds the corners of a node that sit flush in the host's rounded corners, the way
-- Figma clips them.
function Pure.InheritCornerRadii(host : {[string] : any}, node : {[string] : any}) : {[string] : any}
	local Bounds = Pure.GetNodeBounds(node)
	local IsLeft = Bounds.Left <= EDGE_TOLERANCE
	local IsTop = Bounds.Top <= EDGE_TOLERANCE
	local IsRight = Bounds.Right >= host.Size.X - EDGE_TOLERANCE
	local IsBottom = Bounds.Bottom >= host.Size.Y - EDGE_TOLERANCE
	local Radii = node.CornerRadii
	local HostRadii = host.CornerRadii

	return Pure.CompileCornerRadii({
		TopLeft = math.max(Radii.TopLeft, if IsTop and IsLeft then HostRadii.TopLeft else 0),
		TopRight = math.max(Radii.TopRight, if IsTop and IsRight then HostRadii.TopRight else 0),
		BottomRight = math.max(Radii.BottomRight, if IsBottom and IsRight then HostRadii.BottomRight else 0),
		BottomLeft = math.max(Radii.BottomLeft, if IsBottom and IsLeft then HostRadii.BottomLeft else 0),
	})
end

-- Returns the canvas that fits every child, along the axes Figma's overflow scrolls
-- (vertical when it does not say). An axis that only overflows by a sliver (strokes,
-- rounding) keeps the frame's size, so it does not scroll.
function Pure.GetScrollCanvas(node : {[string] : any}) : {[string] : number}
	local Width = node.Size.X
	local Height = node.Size.Y
	local IsWide = node.OverflowDirection == "HORIZONTAL" or node.OverflowDirection == "BOTH"
	local IsTall = node.OverflowDirection ~= "HORIZONTAL"
	local Right = 0
	local Bottom = 0

	for _, child in node.Children.Root do
		local Bounds = Pure.GetNodeBounds(child)
		Right = math.max(Right, Bounds.Right + node.LayoutPaddingRight)
		Bottom = math.max(Bottom, Bounds.Bottom + node.LayoutPaddingBottom)
	end

	return {
		X = if IsWide and Right > Width * (1 + SCROLL_TOLERANCE) then Right else Width,
		Y = if IsTall and Bottom > Height * (1 + SCROLL_TOLERANCE) then Bottom else Height,
	}
end

-- Mirrors Creator class resolution for sync image rasterization.
-- settings.importFramesAsFrames / importTextAsText default true when nil.
function Pure.ResolveImportClassName(nodeName : string, rawType : unknown, isText : boolean?, settings : {[string] : boolean}?) : string
	local Actions = Pure.GetActionsFromName(tostring(nodeName or ""))
	local Settings = settings or {}

	if Actions.ClassImageButton then
		return "ImageButton"
	end

	if Actions.ClassImageLabel then
		return "ImageLabel"
	end

	if Actions.ClassFrame then
		return "Frame"
	end

	if Actions.ClassScrollingFrame then
		return "ScrollingFrame"
	end

	if Actions.ClassTextLabel then
		return "TextLabel"
	end

	local Raw = tostring(rawType or "")
	local ImportFrames = Settings.importFramesAsFrames ~= false and Settings.ImportFramesAsFrames ~= false
	local ImportText = Settings.importTextAsText ~= false and Settings.ImportTextAsText ~= false

	if isText == true or Raw == "TEXT" then
		if ImportText then
			return "TextLabel"
		end

		return "ImageLabel"
	end

	if Raw == "FRAME" or Raw == "GROUP" or Raw == "COMPONENT" or Raw == "INSTANCE" then
		if ImportFrames then
			return "Frame"
		end

		return "ImageLabel"
	end

	if Pure.IsVectorShapeType(Raw) then
		return "ImageLabel"
	end

	return "ImageLabel"
end

function Pure.NeedsRasterImage(className : string) : boolean
	return className == "ImageLabel" or className == "ImageButton"
end

function Pure.FormatRbxAssetId(assetId : unknown) : string
	local AsString = tostring(assetId or "")

	if AsString == "" then
		return ""
	end

	if AsString:sub(1, 13) == "rbxassetid://" then
		return AsString
	end

	local Digits = AsString:match("(%d+)")

	if not Digits then
		return ""
	end

	return `rbxassetid://{Digits}`
end

-- Figma often leaves strokeWeight set even when strokes is empty. A stroke only
-- counts if weight is positive and at least one stroke paint is visible.
-- Figma free form uses layoutMode "NONE" but can still expose leftover itemSpacing.
function Pure.HasAutoLayoutMode(layoutMode : unknown) : boolean
	return type(layoutMode) == "string" and layoutMode ~= "" and layoutMode ~= "NONE"
end

function Pure.HasVisibleStroke(node : {[string] : any}) : boolean
	local StrokeWeight = tonumber(node.strokeWeight)

	if StrokeWeight == nil or StrokeWeight <= 0 then
		return false
	end

	local Strokes = node.strokes

	if type(Strokes) ~= "table" then
		return false
	end

	for _, stroke in Strokes do
		if type(stroke) ~= "table" then
			continue
		end

		if stroke.visible == false then
			continue
		end

		local Opacity = stroke.opacity

		if type(Opacity) == "number" and Opacity <= 0 then
			continue
		end

		return true
	end

	return false
end

function Pure.GetStrokeWeight(node : {[string] : any}) : number
	if not Pure.HasVisibleStroke(node) then
		return 0
	end

	return tonumber(node.strokeWeight) or 0
end

-- UIStroke ScaledSize thickness is a fraction of the GuiObject's size. Match Figma
-- pixels with strokePixels / min(width, height). For text, prefer TextSize when it is
-- smaller than the label bounds so Contextual strokes track glyphs, not padded boxes.
function Pure.ToScaledStrokeThickness(strokePixels : number, sizeX : number, sizeY : number, fallbackMinAxis : number?, textSize : number?) : number
	local StrokePixels = tonumber(strokePixels) or 0
	local ElementMinAxis = math.min(tonumber(sizeX) or 0, tonumber(sizeY) or 0)
	local TextSize = tonumber(textSize) or 0
	local Axis = ElementMinAxis

	if TextSize > 0 then
		if Axis <= 0 then
			Axis = TextSize
		else
			Axis = math.min(Axis, TextSize)
		end
	end

	if Axis <= 0 then
		local Fallback = tonumber(fallbackMinAxis) or 0

		if Fallback <= 0 or StrokePixels <= 0 then
			return 0
		end

		return StrokePixels / Fallback
	end

	if StrokePixels <= 0 then
		return 0
	end

	return StrokePixels / Axis
end

-- Font.fromName accepts any name, and Studio draws the ones it lacks in Source Sans,
-- so only names in studioFamilies are ever returned.
function Pure.ResolveFontFamily(family : unknown, studioFamilies : {[string] : any}) : string
	local NormalizedName = tostring(family or ""):lower():gsub("[^%w]", "")

	-- Figma names it "Source Sans Pro" or "Source Sans 3" depending on the version.
	if NormalizedName:sub(1, 10) == "sourcesans" then
		return "SourceSansPro"
	end

	if FONT_FAMILY_ALIASES[NormalizedName] then
		return FONT_FAMILY_ALIASES[NormalizedName]
	end

	for studioFamily in studioFamilies do
		if studioFamily:lower() == NormalizedName then
			return studioFamily
		end
	end

	return FALLBACK_FONT_FAMILY
end

-- Returns the Figma line height in pixels, or nil when Figma sizes lines automatically.
function Pure.GetLineHeightPixels(lineHeight : {[string] : any}?, fontSize : number) : number?
	if type(lineHeight) ~= "table" then
		return nil
	end

	local Value = tonumber(lineHeight.value)

	if not Value or Value <= 0 then
		return nil
	end

	if lineHeight.unit == "PIXELS" then
		return Value
	end

	if lineHeight.unit == "PERCENT" then
		return fontSize * Value / 100
	end

	return nil
end

-- Returns the top and bottom padding that keep scaled text at its Figma size.
-- Figma centers each line in its line height, while Roblox only spaces the gaps
-- between lines, so half a gap belongs on each end.
function Pure.GetTextPadding(boxHeight : number, lineHeight : number, naturalLineHeight : number, wrappedLines : number, alignY : string) : (number, number)
	-- Text never overflows its box, even when it does in Figma.
	local LineLimit = math.max(math.round(boxHeight / lineHeight), 1)
	local FreeSpace = boxHeight - math.min(wrappedLines, LineLimit) * lineHeight
	local HalfGap = (lineHeight - naturalLineHeight) / 2
	local TopSpace = FreeSpace * TEXT_Y_FRACTION[alignY]

	return HalfGap + TopSpace, HalfGap + FreeSpace - TopSpace
end

-- Roblox blurs wider than Figma for the same radius. Both scales were measured
-- by comparing Studio renders with Figma renders.
function Pure.ToShapeBlur(figmaRadius : number) : number
	return figmaRadius * SHAPE_BLUR_SCALE
end

function Pure.ToTextBlur(figmaRadius : number) : number
	return figmaRadius * TEXT_BLUR_SCALE
end

-- Past this Figma blur, a Roblox text shadow looks less like Figma than a soft block does.
function Pure.IsBlurTooWideForText(blurRadius : number, textSize : number) : boolean
	return blurRadius > textSize * TEXT_BLUR_LIMIT
end

-- Estimates how tall the letters are as one block, and how much of that block is ink.
function Pure.GetTextInk(lineCount : number, textSize : number, lineSpacing : number, fontWeight : number) : {[string] : number}
	local BlockHeight = textSize * (1 + (lineCount - 1) * lineSpacing)
	local InkHeight = BlockHeight - textSize * (1 - CAP_HEIGHT_RATIO)
	local LetterCoverage = fontWeight * INK_PER_WEIGHT + BASE_INK

	return {
		Height = InkHeight,
		BlockHeight = BlockHeight,
		Coverage = math.min(LetterCoverage * lineCount * CAP_HEIGHT_RATIO * textSize / InkHeight, 1),
	}
end

-- Roblox draws a Shape shadow too faint once its blur is wide for its height.
function Pure.GetThinShadowGain(blurRadius : number, height : number) : number
	return 1 + math.max(blurRadius / height - 0.5, 0) * THIN_SHADOW_LOSS
end

function Pure.HasMeaningfulShadow(shadow : {[string] : any}?) : boolean
	if type(shadow) ~= "table" then
		return false
	end

	local Radius = tonumber(shadow.Radius) or 0
	local Spread = tonumber(shadow.Spread) or 0

	if Radius > 0 or Spread > 0 then
		return true
	end

	local Offset = shadow.Offset
	local OffsetX = 0
	local OffsetY = 0

	if typeof(Offset) == "Vector2" then
		OffsetX = Offset.X
		OffsetY = Offset.Y
	elseif type(Offset) == "table" then
		OffsetX = tonumber(Offset.X or Offset.x) or 0
		OffsetY = tonumber(Offset.Y or Offset.y) or 0
	end

	return (OffsetX * OffsetX + OffsetY * OffsetY) > 0
end

function Pure.IsImageClass(instance : Instance) : boolean
	return instance:IsA("ImageLabel") or instance:IsA("ImageButton")
end

-- Figma cornerRadius / cornerRadii → Roblox UICorner per-corner px values.
function Pure.CompileCornerRadii(source : unknown, fallbackRadius : unknown) : {[string] : any}
	local Fallback = tonumber(fallbackRadius) or 0
	local TopLeft = Fallback
	local TopRight = Fallback
	local BottomRight = Fallback
	local BottomLeft = Fallback

	if type(source) == "table" then
		local Radii = source :: {[string] : any}
		TopLeft = tonumber(Radii.topLeft or Radii.TopLeft) or Fallback
		TopRight = tonumber(Radii.topRight or Radii.TopRight) or Fallback
		BottomRight = tonumber(Radii.bottomRight or Radii.BottomRight) or Fallback
		BottomLeft = tonumber(Radii.bottomLeft or Radii.BottomLeft) or Fallback
	elseif type(source) == "number" then
		local Uniform = source
		TopLeft = Uniform
		TopRight = Uniform
		BottomRight = Uniform
		BottomLeft = Uniform
	end

	local Max = math.max(TopLeft, TopRight, BottomRight, BottomLeft)
	local UniformCorners = TopLeft == TopRight and TopRight == BottomRight and BottomRight == BottomLeft

	return {
		TopLeft = TopLeft,
		TopRight = TopRight,
		BottomRight = BottomRight,
		BottomLeft = BottomLeft,
		Max = Max,
		Uniform = UniformCorners,
	}
end

function Pure.HasCornerRadius(corners : {[string] : any}?) : boolean
	return type(corners) == "table" and (tonumber(corners.Max) or 0) > 0
end

-- How far a Figma stroke reaches past the element's edge.
function Pure.GetOuterStroke(strokePixels : number?, strokeAlign : string?) : number
	local Stroke = math.max(0, tonumber(strokePixels) or 0)
	local Align = tostring(strokeAlign or "CENTER"):upper()

	if Align == "OUTSIDE" then
		return Stroke
	end

	if Align == "INSIDE" then
		return 0
	end

	-- CENTER (Figma default) and unknown aligns
	return Stroke * 0.5
end

-- Figma cornerRadius is the path radius. CENTER/OUTSIDE strokes make the outer
-- silhouette rounder (about +stroke/2 or +stroke). Roblox Outer UIStroke often
-- keeps the fill's corner family, so bake that outer boost into UICorner Offset.
function Pure.ToEffectiveCornerPixels(cornerPixels : number, strokePixels : number?, strokeAlign : string?) : number
	return math.max(0, tonumber(cornerPixels) or 0) + Pure.GetOuterStroke(strokePixels, strokeAlign)
end

-- True for a Figma export node (has type/name). False for envelope keys like meta.
function Pure.IsImportNode(node : unknown) : boolean
	if type(node) ~= "table" then
		return false
	end

	return type((node :: any).type) == "string" or type((node :: any).name) == "string"
end

-- Pull the nodes array out of `{ meta, nodes }`, `{ Root }`, or a bare array.
-- Never return the envelope itself (that created AUTOIMPORT stubs from meta/nodes).
function Pure.ExtractImportNodes(data : unknown) : {any}
	if type(data) ~= "table" then
		return {}
	end

	local TableData = data :: {[any] : any}
	local Candidates = {
		TableData.nodes,
		TableData.Nodes,
		TableData.Root,
	}

	for _, candidate in Candidates do
		if type(candidate) ~= "table" then
			continue
		end

		-- Already-interpreted shape `{ Root = { ... } }`.
		if type(candidate.Root) == "table" then
			return Pure.ExtractImportNodes(candidate)
		end

		local Extracted = {}

		for _, entry in candidate do
			if Pure.IsImportNode(entry) then
				table.insert(Extracted, entry)
			end
		end

		if #Extracted > 0 then
			return Extracted
		end
	end

	-- Bare array of nodes.
	if Pure.IsImportNode(TableData[1]) then
		local Extracted = {}

		for _, entry in TableData do
			if Pure.IsImportNode(entry) then
				table.insert(Extracted, entry)
			end
		end

		return Extracted
	end

	return {}
end

-- Figma textAlignHorizontal → Roblox TextXAlignment name.
-- JUSTIFIED has no Roblox equivalent; fall back to Left.
function Pure.MapFigmaTextXAlignment(value : unknown) : string
	local Normalized = tostring(value or "LEFT"):upper()

	if Normalized == "CENTER" then
		return "Center"
	end

	if Normalized == "RIGHT" then
		return "Right"
	end

	return "Left"
end

-- Figma textAlignVertical → Roblox TextYAlignment name.
function Pure.MapFigmaTextYAlignment(value : unknown) : string
	local Normalized = tostring(value or "TOP"):upper()

	if Normalized == "CENTER" then
		return "Center"
	end

	if Normalized == "BOTTOM" then
		return "Bottom"
	end

	return "Top"
end

-- Figma fontName.style (e.g. "Bold Italic") → Roblox FontWeight / FontStyle names.
function Pure.MapFigmaFontFace(style : unknown) : (string, string)
	local Normalized = tostring(style or "Regular"):lower():gsub("%s+", "")
	local IsItalic = Normalized:find("italic", 1, true) ~= nil
	local Weight = "Regular"

	if Normalized:find("thin", 1, true) then
		Weight = "Thin"
	elseif Normalized:find("extralight", 1, true) or Normalized:find("ultralight", 1, true) then
		Weight = "ExtraLight"
	elseif Normalized:find("light", 1, true) then
		Weight = "Light"
	elseif Normalized:find("medium", 1, true) then
		Weight = "Medium"
	elseif Normalized:find("semibold", 1, true) or Normalized:find("demibold", 1, true) then
		Weight = "SemiBold"
	elseif Normalized:find("extrabold", 1, true) or Normalized:find("ultrabold", 1, true) then
		Weight = "ExtraBold"
	elseif Normalized:find("black", 1, true) or Normalized:find("heavy", 1, true) then
		Weight = "Heavy"
	elseif Normalized:find("bold", 1, true) then
		Weight = "Bold"
	end

	return Weight, if IsItalic then "Italic" else "Normal"
end

function Pure.MapFigmaGradientType(figmaType : unknown) : string
	local TypeName = tostring(figmaType or "")

	if TypeName == "GRADIENT_RADIAL" then
		return "Radial"
	end

	if TypeName == "GRADIENT_ANGULAR" then
		return "Conical"
	end

	if TypeName == "GRADIENT_DIAMOND" then
		return "Elliptical"
	end

	return "Linear"
end

-- UIGradient Rotation is clockwise degrees from left→right.
function Pure.GradientRotationFromTransform(transform : unknown) : number
	if type(transform) ~= "table" then
		return 0
	end

	local Row1 = (transform :: any)[1]

	if type(Row1) ~= "table" then
		return 0
	end

	local A = tonumber(Row1[1]) or 1
	local B = tonumber(Row1[2]) or 0

	return math.deg(math.atan2(B, A))
end

local MAX_GRADIENT_STOPS = 6

local function EnsureEndpointKeypoints(keypoints : {{Time : number, [string] : any}})
	if #keypoints == 0 then
		return
	end

	table.sort(keypoints, function(left, right)
		return left.Time < right.Time
	end)

	if keypoints[1].Time > 0 then
		local First = table.clone(keypoints[1])
		First.Time = 0
		table.insert(keypoints, 1, First)
	end

	if keypoints[#keypoints].Time < 1 then
		local Last = table.clone(keypoints[#keypoints])
		Last.Time = 1
		table.insert(keypoints, Last)
	end

	-- ColorSequence/NumberSequence need unique times; nudge exact dupes.
	for index = #keypoints, 2, -1 do
		if keypoints[index].Time == keypoints[index - 1].Time then
			keypoints[index].Time = math.min(1, keypoints[index].Time + 0.0001 * index)
		end
	end

	if #keypoints <= MAX_GRADIENT_STOPS then
		return
	end

	local Compact = {keypoints[1]}
	local InnerCount = MAX_GRADIENT_STOPS - 2

	for index = 1, InnerCount do
		local SourceIndex = 1 + math.floor(index * (#keypoints - 1) / (InnerCount + 1))
		table.insert(Compact, keypoints[SourceIndex])
	end

	table.insert(Compact, keypoints[#keypoints])
	table.clear(keypoints)

	for _, point in Compact do
		table.insert(keypoints, point)
	end
end

-- Topmost visible SOLID or GRADIENT_* fill (Figma paints stack bottom→top).
function Pure.GetPrimaryFill(fills : unknown) : {[string] : any}?
	if type(fills) ~= "table" then
		return nil
	end

	local Chosen = nil

	for _, fill in fills :: {any} do
		if type(fill) ~= "table" then
			continue
		end

		if fill.visible == false then
			continue
		end

		-- Keep opacity 0 fills: they mean fully transparent paint, not "no fill".
		local FillType = tostring(fill.type or "")

		if FillType == "SOLID" or FillType:sub(1, 9) == "GRADIENT_" then
			Chosen = fill
		end
	end

	return Chosen
end

function Pure.CompileGradientFromFill(fill : {[string] : any}?) : {[string] : any}?
	if type(fill) ~= "table" then
		return nil
	end

	local FillType = tostring(fill.type or "")

	if FillType:sub(1, 9) ~= "GRADIENT_" then
		return nil
	end

	local FillOpacity = tonumber(fill.opacity) or 1

	if FillOpacity <= 0 then
		return nil
	end

	local Stops = fill.gradientStops

	if type(Stops) ~= "table" then
		return nil
	end
	local Colors = {}
	local Transparencies = {}

	for _, stop in Stops do
		if type(stop) ~= "table" then
			continue
		end

		local Color = stop.color

		if type(Color) ~= "table" then
			continue
		end

		local Time = math.clamp(tonumber(stop.position) or 0, 0, 1)
		local Alpha = math.clamp((tonumber(Color.a) or 1) * FillOpacity, 0, 1)

		table.insert(Colors, {
			Time = Time,
			R = tonumber(Color.r) or 0,
			G = tonumber(Color.g) or 0,
			B = tonumber(Color.b) or 0,
		})
		table.insert(Transparencies, {
			Time = Time,
			Transparency = 1 - Alpha,
		})
	end

	if #Colors < 2 then
		return nil
	end

	EnsureEndpointKeypoints(Colors)
	EnsureEndpointKeypoints(Transparencies)

	return {
		Type = Pure.MapFigmaGradientType(FillType),
		Rotation = Pure.GradientRotationFromTransform(fill.gradientTransform),
		Colors = Colors,
		Transparencies = Transparencies,
	}
end

function Pure.HasGradient(gradient : {[string] : any}?) : boolean
	return type(gradient) == "table" and type(gradient.Colors) == "table" and #gradient.Colors >= 2
end

return Pure
