-- Plugin-level sync / auto-import settings (used before a ScreenGui exists).
local SettingsStore = {}

local Defaults = {
	KeepAspectRatio = true,
	ClipImportedFrames = true,
	RoundedFramesAsCanvasGroups = false,
	ImportFramesAsFrames = true,
	ImportTextAsText = true,
	ScaleText = true,
	ImportStrokesAsUIStroke = true,
	ApplyBackgroundColor = true,
	ApplyAutoLayout = true,
	RespectCornerRadius = true,
	RespectFrameOpacity = true,
	DefaultMiddleAnchor = false,
	TopLevelConstraints = true,
	UseUIShadows = true,
	UseUIGradients = true,
	AutoApproveSyncRequests = false,
}

local Values = table.clone(Defaults)

function SettingsStore.GetDefaults() : {[string] : boolean}
	return table.clone(Defaults)
end

function SettingsStore.GetAll() : {[string] : boolean}
	return table.clone(Values)
end

function SettingsStore.Get(key : string) : boolean
	if Values[key] == nil then
		return Defaults[key] == true
	end

	return Values[key] == true
end

function SettingsStore.Set(key : string, value : boolean)
	if Defaults[key] == nil then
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
	seam.New(screenGui, {
		[seam.Attribute("FigmaSetting_IsAspectRatioConstrained")] = SettingsStore.Get("KeepAspectRatio"),
		[seam.Attribute("FigmaSetting_ImportFramesAsFrames")] = SettingsStore.Get("ImportFramesAsFrames"),
		[seam.Attribute("FigmaSetting_ImportTextAsText")] = SettingsStore.Get("ImportTextAsText"),
		[seam.Attribute("FigmaSetting_ScaleText")] = SettingsStore.Get("ScaleText"),
		[seam.Attribute("FigmaSetting_ImportStrokesAsUIStroke")] = SettingsStore.Get("ImportStrokesAsUIStroke"),
		[seam.Attribute("FigmaSetting_ApplyBackgroundColor")] = SettingsStore.Get("ApplyBackgroundColor"),
		[seam.Attribute("FigmaSetting_ApplyAutoLayout")] = SettingsStore.Get("ApplyAutoLayout"),
		[seam.Attribute("FigmaSetting_RespectAutoImportCornerRadius")] = SettingsStore.Get("RespectCornerRadius"),
		[seam.Attribute("FigmaSetting_RespectAutoImportFrameOpacity")] = SettingsStore.Get("RespectFrameOpacity"),
		[seam.Attribute("FigmaSetting_DefaultMiddleAnchor")] = SettingsStore.Get("DefaultMiddleAnchor"),
		[seam.Attribute("FigmaSetting_TopLevelConstraints")] = SettingsStore.Get("TopLevelConstraints"),
		[seam.Attribute("FigmaSetting_ClipImportedFrames")] = SettingsStore.Get("ClipImportedFrames"),
		[seam.Attribute("FigmaSetting_RoundedFramesAsCanvasGroups")] = SettingsStore.Get("RoundedFramesAsCanvasGroups"),
		[seam.Attribute("FigmaSetting_UseUIShadows")] = SettingsStore.Get("UseUIShadows"),
		[seam.Attribute("FigmaSetting_UseUIGradients")] = SettingsStore.Get("UseUIGradients"),
	})
end

return SettingsStore
