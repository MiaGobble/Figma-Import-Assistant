local Data = {}

-- Imports
local Pure = require(script.Parent.Parent.Parent.Pure)
local SettingsStore = require(script.Parent.Parent.Parent.Sync.SettingsStore)

local function FindRootScreenGui(selected : Instance?) : ScreenGui?
	if not selected then
		return nil
	end

	if selected:IsA("ScreenGui") then
		return selected
	end

	return selected:FindFirstAncestorWhichIsA("ScreenGui")
end

local function SetInputText(inputRefs : {[string] : any}, key : string, text : string)
	local Ref = inputRefs[key]

	if Ref then
		Ref.Text = text
	end
end

local function ReadAttributeBoolean(instance : Instance, attributeName : string, defaultValue : boolean) : boolean
	local Value = instance:GetAttribute(attributeName)

	if Value == nil then
		return defaultValue
	end

	return Value == true
end

function Data.ApplySelectionToInputs(selected : Instance?, inputRefs : {[string] : any}, settingValues : {[string] : any})
	local Position = selected and (selected:GetAttribute("FigmaPosition") or Vector2.new(0, 0)) or Vector2.new(0, 0)
	local Size = selected and (selected:GetAttribute("FigmaSize") or Vector2.new(100, 100)) or Vector2.new(100, 100)

	if selected and selected:IsA("GuiObject") then
		if not selected:GetAttribute("FigmaPosition") then
			Position = Vector2.new(selected.Position.X.Offset, selected.Position.Y.Offset)
		end

		if not selected:GetAttribute("FigmaSize") then
			Size = Vector2.new(selected.Size.X.Offset, selected.Size.Y.Offset)
		end
	end

	local ShadowOffset = selected and (selected:GetAttribute("FigmaShadowOffset") or Vector2.new(0, 0)) or Vector2.new(0, 0)
	local IsGuiObject = selected ~= nil and selected:IsA("GuiObject")

	SetInputText(inputRefs, "XPosition", tostring(Position.X))
	SetInputText(inputRefs, "YPosition", tostring(Position.Y))
	SetInputText(inputRefs, "Width", tostring(Size.X))
	SetInputText(inputRefs, "Height", tostring(Size.Y))
	SetInputText(inputRefs, "Name", if selected then selected.Name else "")
	SetInputText(inputRefs, "AnchorPointX", if IsGuiObject then tostring(selected.AnchorPoint.X) else "0")
	SetInputText(inputRefs, "AnchorPointY", if IsGuiObject then tostring(selected.AnchorPoint.Y) else "0")
	SetInputText(inputRefs, "Rotation", if IsGuiObject then tostring(selected.Rotation) else "0")
	SetInputText(inputRefs, "StrokeThickness", tostring(if selected then selected:GetAttribute("FigmaStrokeThickness") or 0 else 0))
	SetInputText(inputRefs, "ShadowX", tostring(ShadowOffset.X))
	SetInputText(inputRefs, "ShadowY", tostring(ShadowOffset.Y))
	SetInputText(inputRefs, "ShadowSpread", tostring(if selected then selected:GetAttribute("FigmaShadowSpread") or 0 else 0))
	SetInputText(inputRefs, "ShadowRadius", tostring(if selected then selected:GetAttribute("FigmaShadowRadius") or 0 else 0))

	if selected and (selected:IsA("ImageLabel") or selected:IsA("ImageButton")) then
		SetInputText(inputRefs, "ImageId", selected.Image:gsub("rbxassetid://", ""))
	else
		SetInputText(inputRefs, "ImageId", "")
	end

	if not selected then
		return
	end

	settingValues.KeepAspectRatio.Value = ReadAttributeBoolean(selected, "FigmaSetting_IsAspectRatioConstrained", true)
	settingValues.ClipDescendants.Value = ReadAttributeBoolean(selected, "FigmaSetting_ClipDescendants", true)

	local RootGui = FindRootScreenGui(selected)

	if not RootGui then
		return
	end

	for settingName, attributeName in SettingsStore.GetAttributeMap() do
		-- KeepAspectRatio is per-selected-instance in the editor, not the ScreenGui root.
		if settingName == "KeepAspectRatio" or not settingValues[settingName] then
			continue
		end

		settingValues[settingName].Value = ReadAttributeBoolean(RootGui, attributeName, true)
	end
end

function Data.CollectApplyData(selected : Instance?, readText : (string) -> string, settingValues : {[string] : any}) : {[string] : any}
	local PositionAttribute = selected and selected:GetAttribute("FigmaPosition") or Vector2.new(0, 0)
	local SizeAttribute = selected and selected:GetAttribute("FigmaSize") or Vector2.new(100, 100)
	local ShadowOffset = selected and selected:GetAttribute("FigmaShadowOffset") or Vector2.new(0, 0)
	local IsGuiObject = selected ~= nil and selected:IsA("GuiObject")

	return {
		Size = {
			X = Pure.ToNumber(readText("Width"), SizeAttribute.X),
			Y = Pure.ToNumber(readText("Height"), SizeAttribute.Y),
		},
		Position = {
			X = Pure.ToNumber(readText("XPosition"), PositionAttribute.X),
			Y = Pure.ToNumber(readText("YPosition"), PositionAttribute.Y),
		},
		AnchorPoint = {
			X = Pure.ToNumber(readText("AnchorPointX"), if IsGuiObject then selected.AnchorPoint.X else 0),
			Y = Pure.ToNumber(readText("AnchorPointY"), if IsGuiObject then selected.AnchorPoint.Y else 0),
		},
		Rotation = Pure.ToNumber(readText("Rotation"), if IsGuiObject then selected.Rotation else 0),
		Name = if readText("Name") ~= "" then readText("Name") else if selected then selected.Name else "",
		Image = readText("ImageId"),
		Stroke = Pure.ToNumber(readText("StrokeThickness"), if selected then selected:GetAttribute("FigmaStrokeThickness") or 0 else 0),
		Oblique = 0,
		Settings = {
			IsAspectRatioConstrained = settingValues.KeepAspectRatio.Value,
			ClipDescendants = settingValues.ClipDescendants.Value,
			ImportFramesAsFrames = settingValues.ImportFramesAsFrames.Value,
			ImportTextAsText = settingValues.ImportTextAsText.Value,
			ScaleText = settingValues.ScaleText.Value,
			ImportStrokesAsUIStroke = settingValues.ImportStrokesAsUIStroke.Value,
			ApplyBackgroundColor = settingValues.ApplyBackgroundColor.Value,
			ApplyAutoLayout = settingValues.ApplyAutoLayout.Value,
			RespectAutoImportCornerRadius = settingValues.RespectCornerRadius.Value,
			RespectAutoImportFrameOpacity = settingValues.RespectFrameOpacity.Value,
			DefaultMiddleAnchor = settingValues.DefaultMiddleAnchor.Value,
			TopLevelConstraints = settingValues.TopLevelConstraints.Value,
			ClipImportedFrames = settingValues.ClipImportedFrames.Value,
			RoundedFramesAsCanvasGroups = settingValues.RoundedFramesAsCanvasGroups.Value,
			UseUIShadows = settingValues.UseUIShadows.Value,
			UseUIGradients = settingValues.UseUIGradients.Value,
		},
		Shadow = {
			Offset = Vector2.new(
				Pure.ToNumber(readText("ShadowX"), ShadowOffset.X),
				Pure.ToNumber(readText("ShadowY"), ShadowOffset.Y)
			),
			Spread = Pure.ToNumber(readText("ShadowSpread"), if selected then selected:GetAttribute("FigmaShadowSpread") or 0 else 0),
			Radius = Pure.ToNumber(readText("ShadowRadius"), if selected then selected:GetAttribute("FigmaShadowRadius") or 0 else 0),
			Color = Color3.new(0, 0, 0),
			Transparency = if selected then selected:GetAttribute("FigmaShadowTransparency") or 0.5 else 0.5,
		},
	}
end

function Data.ApplyImportSettingsToRoot(seam : any, selected : Instance?, settingValues : {[string] : any})
	local RootGui = FindRootScreenGui(selected)

	if not RootGui then
		return
	end

	local Attributes = {}

	for key, attributeName in SettingsStore.GetAttributeMap() do
		local ValueState = settingValues[key]

		if not ValueState then
			continue
		end

		Attributes[seam.Attribute(attributeName)] = ValueState.Value
	end

	seam.New(RootGui, Attributes)
end

return Data
