local process = require("@lune/process")
local Pure = require("../src/FigmaImportAssistant/Main/Pure")
local SmokeContract = require("../src/FigmaImportAssistant/Main/SmokeContract")
local FontLineRatios = require("../src/FigmaImportAssistant/Main/CorrectionHandler/FontLineRatios")
local fs = require("@lune/fs")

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

Expect(Pure.ToShapeBlur(50) == 43, "ToShapeBlur narrows shape blur to match Figma")
Expect(Pure.ToTextBlur(10) == 3, "ToTextBlur narrows text blur to match Figma")
Expect(Pure.GetOuterStroke(4, "OUTSIDE") == 4, "GetOuterStroke counts all of an outside stroke")
Expect(Pure.GetOuterStroke(4, "CENTER") == 2, "GetOuterStroke counts half of a center stroke")
Expect(Pure.GetOuterStroke(4, "INSIDE") == 0, "GetOuterStroke ignores an inside stroke")
Expect(Pure.GetOuterStroke(nil, nil) == 0, "GetOuterStroke handles no stroke")
Expect(Pure.IsBlurTooWideForText(50, 60) == true, "IsBlurTooWideForText flags a wide glow")
Expect(Pure.IsBlurTooWideForText(12, 60) == false, "IsBlurTooWideForText keeps small text blurs")

-- Reference ink sizes were measured from Studio renders.
local PlainInk = Pure.GetTextInk(1, 60, 1, 900)
Expect(math.abs(PlainInk.Height - 33) < 2, "GetTextInk trims line padding from the ink height")
Expect(math.abs(PlainInk.Coverage - 0.5) < 0.1, "GetTextInk estimates heavy weight coverage")

local TwoLineInk = Pure.GetTextInk(2, 30, 1, 900)
Expect(math.abs(TwoLineInk.Height - 47) < 2, "GetTextInk spans multiple lines")
Expect(TwoLineInk.Coverage < PlainInk.Coverage, "GetTextInk counts line gaps as empty")

local SpacedInk = Pure.GetTextInk(3, 40, 1.3, 900)
Expect(math.abs(SpacedInk.BlockHeight - 144) < 1, "GetTextInk includes line spacing in the block height")
Expect(SpacedInk.Coverage < TwoLineInk.Coverage, "GetTextInk thins out with line spacing")

Expect(Pure.GetLineHeightPixels({unit = "PIXELS", value = 48}, 30) == 48, "GetLineHeightPixels reads pixels")
Expect(Pure.GetLineHeightPixels({unit = "PERCENT", value = 150}, 30) == 45, "GetLineHeightPixels reads percent of font size")
Expect(Pure.GetLineHeightPixels({unit = "AUTO"}, 30) == nil, "GetLineHeightPixels skips auto line height")
Expect(Pure.GetLineHeightPixels(nil, 30) == nil, "GetLineHeightPixels handles mixed or missing line height")

local function ExpectFont(figmaFamily : string?, studioFamily : string)
	Expect(Pure.ResolveFontFamily(figmaFamily, FontLineRatios) == studioFamily, `ResolveFontFamily maps {figmaFamily} to {studioFamily}`)
	Expect(FontLineRatios[studioFamily] ~= nil, `FontLineRatios has {studioFamily}`)
end

ExpectFont("Antique", "RomanAntique")
ExpectFont("Arcade", "PressStart2P")
ExpectFont("Arial", "Arial")
ExpectFont("Bodoni", "AccanthisADFStd")
ExpectFont("Cartoon", "ComicNeueAngular")
ExpectFont("Code", "Inconsolata")
ExpectFont("Comic Neue", "ComicNeueAngular")
ExpectFont("Fantasy", "Balthazar")
ExpectFont("Fredoka", "FredokaOne")
ExpectFont("Fredoka One", "FredokaOne")
ExpectFont("Garamond", "Guru")
ExpectFont("Gotham", "GothamSSm")
ExpectFont("Highway", "HighwayGothic")
ExpectFont("Indie Flower", "IndieFlower")
ExpectFont("Inter", "BuilderSans")
ExpectFont("Legacy", "Arial")
ExpectFont("Montserrat", "Montserrat")
ExpectFont("Press Start 2P", "PressStart2P")
ExpectFont("SciFi", "Zekton")
ExpectFont("Source Sans 3", "SourceSansPro")
ExpectFont("Source Sans Pro", "SourceSansPro")
ExpectFont("Some Missing Font", "BuilderSans")
ExpectFont(nil, "BuilderSans")

local function ExpectPadding(top : number, bottom : number, message : string, ...)
	local Top, Bottom = Pure.GetTextPadding(...)
	Expect(math.abs(Top - top) < 0.01 and math.abs(Bottom - bottom) < 0.01, message)
end

ExpectPadding(16, 16, "GetTextPadding centers text in a taller box", 146, 38, 38, 3, "Center")
ExpectPadding(0, 32, "GetTextPadding leaves room below top text", 146, 38, 38, 3, "Top")
ExpectPadding(32, 0, "GetTextPadding leaves room above bottom text", 146, 38, 38, 3, "Bottom")
ExpectPadding(5, 5, "GetTextPadding splits a tall line height", 144, 48, 38, 3, "Top")
ExpectPadding(-4, -4, "GetTextPadding goes negative for a tight line height", 30, 30, 38, 1, "Top")
ExpectPadding(0, 0, "GetTextPadding ignores wraps that do not fit the box", 38, 38, 38, 2, "Top")

Expect(Pure.GetThinShadowGain(20, 40) == 1, "GetThinShadowGain leaves thick shapes alone")
Expect(math.abs(Pure.GetThinShadowGain(80, 40) - 1 / 0.71) < 0.02, "GetThinShadowGain restores measured thin shape loss")

Expect(Pure.GetDictionaryLength({A = 1, B = 2, C = 3}) == 3, "GetDictionaryLength counts dictionary keys")
Expect(Pure.GetDictionaryLength({}) == 0, "GetDictionaryLength handles empty tables")

local Actions, BaseName = Pure.GetActionsFromName("Hero@GROUP@IGNORE")
Expect(BaseName == "Hero", "GetActionsFromName returns base name")
Expect(Actions.BreakAfter == true, "GetActionsFromName maps GROUP")
Expect(Actions.Continue == true, "GetActionsFromName maps IGNORE")

local TextureActions = Pure.GetActionsFromName("Paint@TEXTURE")
Expect(TextureActions.Continue == true, "GetActionsFromName maps TEXTURE like IGNORE")

local IndependentActions = Pure.GetActionsFromName("Badge@INDEPENDENT")
Expect(IndependentActions.Independent == true, "GetActionsFromName maps INDEPENDENT")

local FitActions = Pure.GetActionsFromName("Icon@TYPE_IMAGE@FIT")
Expect(FitActions.Fit == true, "GetActionsFromName maps FIT")
Expect(FitActions.ClassImageLabel == true, "GetActionsFromName keeps TYPE_IMAGE with FIT")

local NoClipActions = Pure.GetActionsFromName("Panel@NO_CLIP")
Expect(NoClipActions.NoClip == true, "GetActionsFromName maps NO_CLIP")

local ImageActions, ImageName = Pure.GetActionsFromName("Icon@TYPE_IMAGE")
Expect(ImageName == "Icon", "GetActionsFromName keeps plain names")
Expect(ImageActions.ClassImageLabel == true, "GetActionsFromName maps TYPE_IMAGE")

Expect(Pure.HasAutoLayoutMode("HORIZONTAL") == true, "HasAutoLayoutMode accepts HORIZONTAL")
Expect(Pure.HasAutoLayoutMode("VERTICAL") == true, "HasAutoLayoutMode accepts VERTICAL")
Expect(Pure.HasAutoLayoutMode("GRID") == true, "HasAutoLayoutMode accepts GRID")
Expect(Pure.HasAutoLayoutMode("NONE") == false, "HasAutoLayoutMode rejects free form NONE")
Expect(Pure.HasAutoLayoutMode(nil) == false, "HasAutoLayoutMode rejects nil")
Expect(Pure.HasAutoLayoutMode("") == false, "HasAutoLayoutMode rejects empty string")

Expect(Pure.ResolveImportClassName("Panel", "FRAME", false, {importFramesAsFrames = true}) == "Frame", "ResolveImportClassName Infer Frames on")
Expect(Pure.ResolveImportClassName("Panel", "FRAME", false, {importFramesAsFrames = false}) == "ImageLabel", "ResolveImportClassName Infer Frames off")
Expect(Pure.ResolveImportClassName("Title", "TEXT", true, {importTextAsText = true}) == "TextLabel", "ResolveImportClassName Infer Text on")
Expect(Pure.ResolveImportClassName("Icon@TYPE_BUTTON", "FRAME", false, {}) == "ImageButton", "ResolveImportClassName TYPE_BUTTON tag")
Expect(Pure.IsVectorShapeType("VECTOR") == true, "IsVectorShapeType VECTOR")
Expect(Pure.IsVectorShapeType("BOOLEAN_OPERATION") == true, "IsVectorShapeType BOOLEAN_OPERATION")
Expect(Pure.IsVectorShapeType("FRAME") == false, "IsVectorShapeType rejects FRAME")
Expect(Pure.ResolveImportClassName("Star", "STAR", false, {}) == "ImageLabel", "ResolveImportClassName STAR is ImageLabel")

local NormalizedRT = Pure.NormalizeVectorTransform(10, 20, 0)
Expect(NormalizedRT[1][3] == 10 and NormalizedRT[2][3] == 20, "NormalizeVectorTransform translation")
Expect(math.abs(NormalizedRT[1][1] - 1) < 1e-9 and math.abs(NormalizedRT[2][1]) < 1e-9, "NormalizeVectorTransform identity rotation")
Expect(Pure.NeedsRasterImage("ImageLabel") == true, "NeedsRasterImage ImageLabel")
Expect(Pure.NeedsRasterImage("Frame") == false, "NeedsRasterImage Frame")
Expect(Pure.FormatRbxAssetId("12345") == "rbxassetid://12345", "FormatRbxAssetId digits")
Expect(Pure.FormatRbxAssetId("rbxassetid://99") == "rbxassetid://99", "FormatRbxAssetId passthrough")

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
Expect(
	math.abs(Pure.ToScaledStrokeThickness(2, 200, 40, nil, 24) - (2 / 24)) < 1e-9,
	"ToScaledStrokeThickness uses TextSize when smaller than label"
)
Expect(
	math.abs(Pure.ToScaledStrokeThickness(2, 80, 18, nil, 24) - (2 / 18)) < 1e-9,
	"ToScaledStrokeThickness keeps label min axis when tighter than TextSize"
)
Expect(
	math.abs(Pure.ToScaledStrokeThickness(1, 0, 0, 888.5, 14) - (1 / 14)) < 1e-9,
	"ToScaledStrokeThickness prefers TextSize over viewport fallback"
)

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

Expect(Pure.MapFigmaGradientType("GRADIENT_LINEAR") == "Linear", "MapFigmaGradientType linear")
Expect(Pure.MapFigmaGradientType("GRADIENT_RADIAL") == "Radial", "MapFigmaGradientType radial")
Expect(Pure.MapFigmaGradientType("GRADIENT_ANGULAR") == "Conical", "MapFigmaGradientType angular")
Expect(Pure.MapFigmaGradientType("GRADIENT_DIAMOND") == "Elliptical", "MapFigmaGradientType diamond")

local GradRotation = Pure.GradientRotationFromTransform({
	{0, 1, 0},
	{-1, 0, 0},
})
Expect(math.abs(GradRotation - 90) < 0.01, "GradientRotationFromTransform 90deg")

local SolidPrimary = Pure.GetPrimaryFill({
	{type = "SOLID", visible = true, opacity = 1, color = {r = 1, g = 0, b = 0, a = 1}},
	{type = "GRADIENT_LINEAR", visible = true, opacity = 1, gradientStops = {
		{position = 0, color = {r = 1, g = 0, b = 0, a = 1}},
		{position = 1, color = {r = 0, g = 0, b = 1, a = 0.5}},
	}},
})
Expect(SolidPrimary ~= nil and SolidPrimary.type == "GRADIENT_LINEAR", "GetPrimaryFill prefers topmost gradient")

local Compiled = Pure.CompileGradientFromFill({
	type = "GRADIENT_LINEAR",
	opacity = 0.8,
	gradientTransform = {{1, 0, 0}, {0, 1, 0}},
	gradientStops = {
		{position = 0.25, color = {r = 1, g = 0, b = 0, a = 1}},
		{position = 0.75, color = {r = 0, g = 0, b = 1, a = 0.5}},
	},
})
Expect(Pure.HasGradient(Compiled), "CompileGradientFromFill builds gradient")
Expect(Compiled.Type == "Linear", "CompileGradientFromFill type")
Expect(#Compiled.Colors >= 2, "CompileGradientFromFill colors")
Expect(Compiled.Colors[1].Time == 0 and Compiled.Colors[#Compiled.Colors].Time == 1, "CompileGradientFromFill endpoints")
Expect(math.abs(Compiled.Transparencies[1].Transparency - 0.2) < 0.001, "CompileGradientFromFill alpha*opacity at start")
Expect(Pure.CompileGradientFromFill({type = "SOLID", color = {r = 1, g = 1, b = 1, a = 1}}) == nil, "CompileGradientFromFill ignores solid")

local TransparentPrimary = Pure.GetPrimaryFill({
	{type = "SOLID", visible = true, opacity = 0, color = {r = 1, g = 0, b = 0, a = 1}},
})
Expect(TransparentPrimary ~= nil and TransparentPrimary.opacity == 0, "GetPrimaryFill keeps fully transparent solid")
Expect(Pure.CompileGradientFromFill({
	type = "GRADIENT_LINEAR",
	opacity = 0,
	gradientStops = {
		{position = 0, color = {r = 1, g = 0, b = 0, a = 1}},
		{position = 1, color = {r = 0, g = 0, b = 1, a = 1}},
	},
}) == nil, "CompileGradientFromFill skips zero-opacity gradient")

local UniformCorners = Pure.CompileCornerRadii(nil, 12)
Expect(UniformCorners.Uniform == true and UniformCorners.Max == 12, "CompileCornerRadii uniform fallback")
Expect(Pure.HasCornerRadius(UniformCorners), "HasCornerRadius true for uniform")

local MixedCorners = Pure.CompileCornerRadii({
	topLeft = 8,
	topRight = 0,
	bottomRight = 16,
	bottomLeft = 4,
}, 0)
Expect(MixedCorners.Uniform == false, "CompileCornerRadii mixed not uniform")
Expect(MixedCorners.Max == 16, "CompileCornerRadii max")
Expect(MixedCorners.TopRight == 0 and MixedCorners.BottomRight == 16, "CompileCornerRadii per-corner values")
Expect(Pure.HasCornerRadius(Pure.CompileCornerRadii(nil, 0)) == false, "HasCornerRadius false for zero")

Expect(Pure.ToEffectiveCornerPixels(8, 0, "CENTER") == 8, "ToEffectiveCornerPixels no stroke")
Expect(Pure.ToEffectiveCornerPixels(8, 6, "CENTER") == 11, "ToEffectiveCornerPixels center adds half stroke")
Expect(Pure.ToEffectiveCornerPixels(8, 6, "OUTSIDE") == 14, "ToEffectiveCornerPixels outside adds full stroke")
Expect(Pure.ToEffectiveCornerPixels(8, 6, "INSIDE") == 8, "ToEffectiveCornerPixels inside keeps path radius")

Expect(SmokeContract.MainWidgetTitle == "Figma Importer Assistant", "SmokeContract main widget title")
Expect(#SmokeContract.RequiredLabels >= 20, "SmokeContract lists required open UI labels")

local RequiredSet = {}
local DuplicateLabel = nil

for _, label in SmokeContract.RequiredLabels do
	Expect(type(label) == "string" and label ~= "", "SmokeContract label is non-empty string")

	if RequiredSet[label] then
		DuplicateLabel = label
	end

	RequiredSet[label] = true
end

Expect(DuplicateLabel == nil, "SmokeContract required labels are unique")

local HealthyPresent = {}

for _, label in SmokeContract.RequiredLabels do
	HealthyPresent[label] = true
end

Expect(SmokeContract.IsOpenHealthy(HealthyPresent), "SmokeContract healthy when all labels present")
Expect(#SmokeContract.FindMissingLabels({Settings = true}) > 0, "SmokeContract reports missing labels")
Expect(table.find(SmokeContract.FindMissingLabels({Settings = true}), "Infer Gradients") ~= nil, "SmokeContract expects Infer Gradients")

-- Source must still build every required label, or the plugin will fail SmokeOpen on boot.
-- Labels live across Interface pages/components after the SB2-style split.
local function CollectLuauSources(directory : string, bucket : {string})
	for _, name in fs.readDir(directory) do
		local Path = `{directory}/{name}`

		if fs.isDir(Path) then
			CollectLuauSources(Path, bucket)
			continue
		end

		if name:sub(-5) == ".luau" then
			table.insert(bucket, fs.readFile(Path))
		end
	end
end

local InterfaceSources = {}
CollectLuauSources("src/FigmaImportAssistant/Main/Interface", InterfaceSources)
local CombinedUiSource = table.concat(InterfaceSources, "\n")
local InterfaceInitSource = fs.readFile("src/FigmaImportAssistant/Main/Interface/init.luau")

for _, label in SmokeContract.RequiredLabels do
	local Needle = `"{label}"`
	Expect(CombinedUiSource:find(Needle, 1, true) ~= nil, `Interface builds required open label {label}`)
end

Expect(InterfaceInitSource:find("SmokeOpen", 1, true) ~= nil, "Interface.Init runs SmokeOpen on boot")

local function ExpectRow(row : {number}, expected : {number}, message : string)
	local IsMatch = true

	for index, value in expected do
		IsMatch = IsMatch and math.abs(row[index] - value) < 0.001
	end

	Expect(IsMatch, message)
end

local MovedChild = Pure.ToGroupSpace({{1, 0, 103}, {0, 1, 11}}, {{1, 0, 126}, {0, 1, 13}})
ExpectRow(MovedChild[1], {1, 0, 23}, "ToGroupSpace removes the group's X offset")
ExpectRow(MovedChild[2], {0, 1, 2}, "ToGroupSpace removes the group's Y offset")

-- Group turned 90 degrees at (50, 0), child 10 along the group's own X axis.
local TurnedChild = Pure.ToGroupSpace({{0, -1, 50}, {1, 0, 0}}, {{0, -1, 50}, {1, 0, 10}})
ExpectRow(TurnedChild[1], {1, 0, 10}, "ToGroupSpace undoes the group's rotation")
ExpectRow(TurnedChild[2], {0, 1, 0}, "ToGroupSpace keeps a turned child on the group's axis")

local SquashedChild = {{1, 0, 5}, {0, 1, 5}}
Expect(Pure.ToGroupSpace({{0, 0, 0}, {0, 0, 0}}, SquashedChild) == SquashedChild, "ToGroupSpace leaves the child alone when the group has no area")

local function MakeNode(x : number, y : number, width : number, height : number) : {[string] : any}
	return {
		Position = {X = x, Y = y},
		Size = {X = width, Y = height},
		CornerRadii = Pure.CompileCornerRadii(nil, 0),
		LayoutPaddingRight = 0,
		LayoutPaddingBottom = 0,
		Children = {Root = {}},
	}
end

local TurnedNode = MakeNode(50, 0, 20, 10)
TurnedNode.RelativeTransform = {{0, -1, 50}, {1, 0, 0}}
local TurnedBounds = Pure.GetNodeBounds(TurnedNode)
Expect(TurnedBounds.Left == 40 and TurnedBounds.Right == 50, "GetNodeBounds turns the width into height")
Expect(TurnedBounds.Top == 0 and TurnedBounds.Bottom == 20, "GetNodeBounds turns the height into width")

local Card = MakeNode(0, 0, 185, 185)
Card.CornerRadii = Pure.CompileCornerRadii(nil, 20)
Expect(Pure.IsOverflowing(Card, MakeNode(-10, 0, 50, 50)), "IsOverflowing flags a child past the left edge")
Expect(Pure.IsOverflowing(Card, MakeNode(0, 0, 185, 200)), "IsOverflowing flags a child past the bottom edge")
Expect(not Pure.IsOverflowing(Card, MakeNode(-0.5, 0, 186, 185)), "IsOverflowing ignores sub-pixel overflow")

local Footer = Pure.InheritCornerRadii(Card, MakeNode(0, 147, 185, 38))
Expect(Footer.BottomLeft == 20 and Footer.BottomRight == 20, "InheritCornerRadii rounds flush corners")
Expect(Footer.TopLeft == 0 and Footer.TopRight == 0, "InheritCornerRadii keeps other corners square")
Expect(Pure.InheritCornerRadii(Card, MakeNode(8, 8, 100, 100)).Max == 0, "InheritCornerRadii skips inset children")

local ScrollNode = MakeNode(0, 0, 1258, 797)
table.insert(ScrollNode.Children.Root, MakeNode(620, 172, 614, 629))
Expect(Pure.GetScrollCanvas(ScrollNode).Y == 797, "GetScrollCanvas ignores a sliver of overflow")
table.insert(ScrollNode.Children.Root, MakeNode(0, 900, 100, 300))
Expect(Pure.GetScrollCanvas(ScrollNode).Y == 1200, "GetScrollCanvas grows to fit its children")
Expect(Pure.GetScrollCanvas(ScrollNode).X == 1258, "GetScrollCanvas leaves the other axis alone")
ScrollNode.LayoutPaddingBottom = 16
Expect(Pure.GetScrollCanvas(ScrollNode).Y == 1216, "GetScrollCanvas counts bottom padding")

-- The shop's rotated Shape1 reaches past the page's right edge, but the page only scrolls down.
local ShapedPage = MakeNode(0, 0, 1258, 797)
table.insert(ShapedPage.Children.Root, MakeNode(1200, 0, 100, 100))
Expect(Pure.GetScrollCanvas(ShapedPage).X == 1258, "GetScrollCanvas scrolls vertically when Figma does not say")
ShapedPage.OverflowDirection = "BOTH"
Expect(Pure.GetScrollCanvas(ShapedPage).X == 1300, "GetScrollCanvas scrolls sideways when Figma does")
ShapedPage.OverflowDirection = "HORIZONTAL"
table.insert(ShapedPage.Children.Root, MakeNode(0, 900, 100, 100))
Expect(Pure.GetScrollCanvas(ShapedPage).Y == 797, "GetScrollCanvas keeps a sideways list from scrolling down")

if Failed > 0 then
	print(`\n{Failed} test(s) failed`)
	process.exit(1)
end

print("\nAll tests passed")
