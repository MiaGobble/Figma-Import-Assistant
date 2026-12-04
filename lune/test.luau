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

Expect(
	math.abs(Pure.ToScaledStrokeThickness(5, 1265, 743) - (5 / 743)) < 1e-9,
	"ToScaledStrokeThickness uses element min axis for large frames"
)
Expect(
	math.abs(Pure.ToScaledStrokeThickness(3, 200, 33) - (3 / 33)) < 1e-9,
	"ToScaledStrokeThickness keeps small-element strokes proportional"
)
Expect(Pure.ToScaledStrokeThickness(5, 0, 0, 888.5) == 5 / 888.5, "ToScaledStrokeThickness falls back to viewport min axis")
Expect(Pure.ToScaledStrokeThickness(0, 100, 100) == 0, "ToScaledStrokeThickness is zero for no stroke")

Expect(Pure.HasMeaningfulShadow({
	Offset = {X = 0, Y = 0},
	Radius = 0,
	Spread = 0,
}) == false, "HasMeaningfulShadow rejects empty shadows")
Expect(Pure.HasMeaningfulShadow({
	Offset = {X = 2, Y = 4},
	Radius = 0,
	Spread = 0,
}) == true, "HasMeaningfulShadow accepts offset-only shadows")
Expect(Pure.HasMeaningfulShadow({
	Offset = {X = 0, Y = 0},
	Radius = 8,
	Spread = 0,
}) == true, "HasMeaningfulShadow accepts blur-only shadows")

Expect(Pure.MapFigmaTextXAlignment("LEFT") == "Left", "MapFigmaTextXAlignment maps LEFT")
Expect(Pure.MapFigmaTextXAlignment("CENTER") == "Center", "MapFigmaTextXAlignment maps CENTER")
Expect(Pure.MapFigmaTextXAlignment("RIGHT") == "Right", "MapFigmaTextXAlignment maps RIGHT")
Expect(Pure.MapFigmaTextXAlignment("JUSTIFIED") == "Left", "MapFigmaTextXAlignment falls back JUSTIFIED")
Expect(Pure.MapFigmaTextYAlignment("TOP") == "Top", "MapFigmaTextYAlignment maps TOP")
Expect(Pure.MapFigmaTextYAlignment("CENTER") == "Center", "MapFigmaTextYAlignment maps CENTER")
Expect(Pure.MapFigmaTextYAlignment("BOTTOM") == "Bottom", "MapFigmaTextYAlignment maps BOTTOM")

local BoldItalicWeight, BoldItalicStyle = Pure.MapFigmaFontFace("Bold Italic")
Expect(BoldItalicWeight == "Bold", "MapFigmaFontFace Bold Italic weight")
Expect(BoldItalicStyle == "Italic", "MapFigmaFontFace Bold Italic style")

local SemiBoldWeight, SemiBoldStyle = Pure.MapFigmaFontFace("SemiBold")
Expect(SemiBoldWeight == "SemiBold", "MapFigmaFontFace SemiBold weight")
Expect(SemiBoldStyle == "Normal", "MapFigmaFontFace SemiBold style")

local ItalicWeight, ItalicStyle = Pure.MapFigmaFontFace("Italic")
Expect(ItalicWeight == "Regular", "MapFigmaFontFace Italic weight")
Expect(ItalicStyle == "Italic", "MapFigmaFontFace Italic style")

Expect(Pure.IsImportNode({type = "FRAME", name = "Settings"}) == true, "IsImportNode accepts Figma nodes")
Expect(Pure.IsImportNode({plugin = "x", schemaVersion = 2}) == false, "IsImportNode rejects meta")

local Extracted = Pure.ExtractImportNodes({
	meta = {plugin = "x"},
	nodes = {
		{type = "FRAME", name = "Settings", width = 100, height = 50},
	},
})
Expect(#Extracted == 1 and Extracted[1].name == "Settings", "ExtractImportNodes reads envelope.nodes")
Expect(#Pure.ExtractImportNodes({meta = {plugin = "x"}, nodes = {}}) == 0, "ExtractImportNodes ignores empty nodes")

if Failed > 0 then
	print(`\n{Failed} test(s) failed`)
	process.exit(1)
end

print("\nAll tests passed")
