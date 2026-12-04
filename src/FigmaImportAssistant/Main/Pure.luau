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

return Pure
