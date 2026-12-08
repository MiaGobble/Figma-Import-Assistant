local SettingsStore = {}

-- Constants
const DEFAULTS = {
	KeepAspectRatio = true,
	ClipImportedFrames = true,
	RoundedFramesAsCanvasGroups = true,
	ImportFramesAsFrames = true,
	ImportTextAsText = true,
	ScaleText = true,
	ImportStrokesAsUIStroke = true,
	ApplyBackgroundColor = true,
	ApplyAutoLayout = true,
	RespectCornerRadius = true,
	RespectFrameOpacity = true,
	DefaultMiddleAnchor = true,
	TopLevelConstraints = true,
	UseUIShadows = true,
	UseUIGradients = true,
	AutoApproveSyncRequests = false,
}

const ATTRIBUTE_MAP = {
	KeepAspectRatio = "FigmaSetting_IsAspectRatioConstrained",
	ImportFramesAsFrames = "FigmaSetting_ImportFramesAsFrames",
	ImportTextAsText = "FigmaSetting_ImportTextAsText",
	ScaleText = "FigmaSetting_ScaleText",
	ImportStrokesAsUIStroke = "FigmaSetting_ImportStrokesAsUIStroke",
	ApplyBackgroundColor = "FigmaSetting_ApplyBackgroundColor",
	ApplyAutoLayout = "FigmaSetting_ApplyAutoLayout",
	RespectCornerRadius = "FigmaSetting_RespectAutoImportCornerRadius",
	RespectFrameOpacity = "FigmaSetting_RespectAutoImportFrameOpacity",
	DefaultMiddleAnchor = "FigmaSetting_DefaultMiddleAnchor",
	TopLevelConstraints = "FigmaSetting_TopLevelConstraints",
	ClipImportedFrames = "FigmaSetting_ClipImportedFrames",
	RoundedFramesAsCanvasGroups = "FigmaSetting_RoundedFramesAsCanvasGroups",
	UseUIShadows = "FigmaSetting_UseUIShadows",
	UseUIGradients = "FigmaSetting_UseUIGradients",
}

-- Variables
local Values = table.clone(DEFAULTS)

function SettingsStore.GetDefaults() : {[string] : boolean}
	return table.clone(DEFAULTS)
end

function SettingsStore.GetAll() : {[string] : boolean}
	return table.clone(Values)
end

function SettingsStore.Get(key : string) : boolean
	if Values[key] == nil then
		return DEFAULTS[key] == true
	end

	return Values[key] == true
end

function SettingsStore.Set(key : string, value : boolean)
	if DEFAULTS[key] == nil then
		return
	end

	Values[key] = value == true
end

function SettingsStore.SetMany(map : {[string] : boolean})
	for key, value in map do
		SettingsStore.Set(key, value)
	end
end

function SettingsStore.ToFigmaSnapshot() : {[string] : boolean}
	return {
		importFramesAsFrames = SettingsStore.Get("ImportFramesAsFrames"),
		importTextAsText = SettingsStore.Get("ImportTextAsText"),
		scaleText = SettingsStore.Get("ScaleText"),
		importStrokesAsUIStroke = SettingsStore.Get("ImportStrokesAsUIStroke"),
		applyBackgroundColor = SettingsStore.Get("ApplyBackgroundColor"),
		applyAutoLayout = SettingsStore.Get("ApplyAutoLayout"),
		respectCornerRadius = SettingsStore.Get("RespectCornerRadius"),
		respectFrameOpacity = SettingsStore.Get("RespectFrameOpacity"),
		defaultMiddleAnchor = SettingsStore.Get("DefaultMiddleAnchor"),
		topLevelConstraints = SettingsStore.Get("TopLevelConstraints"),
		clipImportedFrames = SettingsStore.Get("ClipImportedFrames"),
		roundedFramesAsCanvasGroups = SettingsStore.Get("RoundedFramesAsCanvasGroups"),
		useUIShadows = SettingsStore.Get("UseUIShadows"),
		useUIGradients = SettingsStore.Get("UseUIGradients"),
		isAspectRatioConstrained = SettingsStore.Get("KeepAspectRatio"),
		autoApproveSyncRequests = SettingsStore.Get("AutoApproveSyncRequests"),
	}
end

function SettingsStore.ApplyToScreenGui(seam : any, screenGui : ScreenGui)
	local Attributes = {}

	for key, attributeName in ATTRIBUTE_MAP do
		Attributes[seam.Attribute(attributeName)] = SettingsStore.Get(key)
	end

	seam.New(screenGui, Attributes)
end

function SettingsStore.GetAttributeMap() : {[string] : string}
	return ATTRIBUTE_MAP
end

return SettingsStore
