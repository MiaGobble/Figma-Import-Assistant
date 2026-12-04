local Pure = {}

-- Constants
const TAG_ACTIONS = {
	GROUP = "BreakAfter",
	IGNORE = "Continue",
	TEXT = "ClassTextLabel",
	TYPE_IMAGE = "ClassImageLabel",
	TYPE_BUTTON = "ClassImageButton",
	TYPE_FRAME = "ClassFrame",
	TYPE_SCROLLING_FRAME = "ClassScrollingFrame",
}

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
	local RawTags = string.split(name, "@")
	local BaseName = RawTags[1]
	local Actions = {}

	for index, tag in RawTags do
		if index > 1 and TAG_ACTIONS[tag] then
			Actions[TAG_ACTIONS[tag]] = true
		end
	end

	return Actions, BaseName
end

-- Figma often leaves strokeWeight set even when strokes is empty. A stroke only
-- counts if weight is positive and at least one stroke paint is visible.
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
-- pixels with strokePixels / min(width, height). No boost or artificial ceiling.
function Pure.ToScaledStrokeThickness(strokePixels : number, sizeX : number, sizeY : number, fallbackMinAxis : number?) : number
	local StrokePixels = tonumber(strokePixels) or 0
	local ElementMinAxis = math.min(tonumber(sizeX) or 0, tonumber(sizeY) or 0)

	if ElementMinAxis <= 0 then
		local Fallback = tonumber(fallbackMinAxis) or 0

		if Fallback <= 0 or StrokePixels <= 0 then
			return 0
		end

		return StrokePixels / Fallback
	end

	if StrokePixels <= 0 then
		return 0
	end

	return StrokePixels / ElementMinAxis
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
	local Normalized = string.upper(tostring(value or "LEFT"))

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
	local Normalized = string.upper(tostring(value or "TOP"))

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
	local Normalized = string.lower(tostring(style or "Regular")):gsub("%s+", "")
	local IsItalic = string.find(Normalized, "italic", 1, true) ~= nil
	local Weight = "Regular"

	if string.find(Normalized, "thin", 1, true) then
		Weight = "Thin"
	elseif string.find(Normalized, "extralight", 1, true) or string.find(Normalized, "ultralight", 1, true) then
		Weight = "ExtraLight"
	elseif string.find(Normalized, "light", 1, true) then
		Weight = "Light"
	elseif string.find(Normalized, "medium", 1, true) then
		Weight = "Medium"
	elseif string.find(Normalized, "semibold", 1, true) or string.find(Normalized, "demibold", 1, true) then
		Weight = "SemiBold"
	elseif string.find(Normalized, "extrabold", 1, true) or string.find(Normalized, "ultrabold", 1, true) then
		Weight = "ExtraBold"
	elseif string.find(Normalized, "black", 1, true) or string.find(Normalized, "heavy", 1, true) then
		Weight = "Heavy"
	elseif string.find(Normalized, "bold", 1, true) then
		Weight = "Bold"
	end

	return Weight, if IsItalic then "Italic" else "Normal"
end

return Pure
