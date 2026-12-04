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

function Pure.ResolveImportMode(mode : unknown) : string
	if type(mode) ~= "string" then
		return "classic"
	end

	local LowerMode = string.lower(mode)

	if LowerMode == "opportunistic" then
		return "opportunistic"
	end

	return "classic"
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

return Pure
