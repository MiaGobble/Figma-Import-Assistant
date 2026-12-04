local process = require("@lune/process")
local Pure = require("../src/FigmaImportAssistant/Main/Pure")

local Failed = 0

local function Expect(condition : boolean, message : string)
	if condition then
		print(`PASS  {message}`)
		return
	end

	Failed += 1
	print(`FAIL  {message}`)
end

Expect(Pure.ToNumber("12", 0) == 12, "ToNumber parses numeric strings")
Expect(Pure.ToNumber("nope", 7) == 7, "ToNumber falls back on invalid input")
Expect(Pure.ToNumber(nil, 3) == 3, "ToNumber falls back on nil")

Expect(Pure.GetDictionaryLength({A = 1, B = 2, C = 3}) == 3, "GetDictionaryLength counts dictionary keys")
Expect(Pure.GetDictionaryLength({}) == 0, "GetDictionaryLength handles empty tables")

Expect(Pure.ResolveImportMode(nil) == "classic", "ResolveImportMode defaults nil to classic")
Expect(Pure.ResolveImportMode("CLASSIC") == "classic", "ResolveImportMode normalizes classic")
Expect(Pure.ResolveImportMode("opportunistic") == "opportunistic", "ResolveImportMode keeps opportunistic")
Expect(Pure.ResolveImportMode("other") == "classic", "ResolveImportMode rejects unknown modes")

local Actions, BaseName = Pure.GetActionsFromName("Hero@GROUP@IGNORE")
Expect(BaseName == "Hero", "GetActionsFromName returns base name")
Expect(Actions.BreakAfter == true, "GetActionsFromName maps GROUP")
Expect(Actions.Continue == true, "GetActionsFromName maps IGNORE")

local ImageActions, ImageName = Pure.GetActionsFromName("Icon@TYPE_IMAGE")
Expect(ImageName == "Icon", "GetActionsFromName keeps plain names")
Expect(ImageActions.ClassImageLabel == true, "GetActionsFromName maps TYPE_IMAGE")

Expect(Pure.HasVisibleStroke({
	strokeWeight = 1,
	strokes = {},
}) == false, "HasVisibleStroke rejects empty strokes with leftover weight")
Expect(Pure.GetStrokeWeight({
	strokeWeight = 1,
	strokes = {},
}) == 0, "GetStrokeWeight is zero when strokes are empty")
Expect(Pure.HasVisibleStroke({
	strokeWeight = 5,
	strokes = {
		{
			type = "SOLID",
			visible = true,
			opacity = 1,
			color = {r = 0, g = 0, b = 0},
		},
	},
}) == true, "HasVisibleStroke accepts visible solid strokes")
Expect(Pure.HasVisibleStroke({
	strokeWeight = 3,
	strokes = {
		{
			type = "SOLID",
			visible = false,
			opacity = 1,
			color = {r = 0, g = 0, b = 0},
		},
	},
}) == false, "HasVisibleStroke rejects invisible stroke paints")
Expect(Pure.GetStrokeWeight({
	strokeWeight = 5,
	strokes = {
		{
			type = "SOLID",
			visible = true,
			opacity = 1,
			color = {r = 0, g = 0, b = 0},
		},
	},
}) == 5, "GetStrokeWeight keeps weight for visible strokes")

if Failed > 0 then
	print(`\n{Failed} test(s) failed`)
	process.exit(1)
end

print("\nAll tests passed")
