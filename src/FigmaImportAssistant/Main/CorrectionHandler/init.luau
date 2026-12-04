local CorrectionHandler = {}

-- Services
const SelectionService = game:GetService("Selection")

-- Imports
local Interface = require(script.Parent.Interface)
local Utility = require(script.Parent.Utility)
local AppImportInterpreter = require(script.AppImportInterpreter)
local Creator = require(script.Creator)
local Applicator = require(script.Applicator)
local Converter = require(script.Converter)

-- Variables
local SelectedInstance : Instance? = nil

function CorrectionHandler.Init()
	Interface.OnApply(function(data, selected)
		if not selected then
			return
		end

		Applicator.ApplyChangesFromData(selected, data)
	end)

	Interface.OnAutoImport(function(importDataJSON, selected)
		if not selected or (not selected:IsA("ScreenGui") and not selected:IsA("GuiObject")) then
			warn(`Auto import requires a selected ScreenGui or GuiObject\n{debug.traceback()}`)
			return
		end

		local RootGui = if selected:IsA("ScreenGui") then selected else selected:FindFirstAncestorWhichIsA("ScreenGui")

		if not RootGui then
			warn(`Auto import target must be a ScreenGui or live under one\n{debug.traceback()}`)
			return
		end

		local Success, InterpretedData = pcall(function()
			return AppImportInterpreter.InterpretJSONData(importDataJSON)
		end)

		if not Success then
			warn(`Failed to parse import JSON: {InterpretedData}\n{debug.traceback()}`)
			return
		end

		if InterpretedData and #InterpretedData.Root > 0 then
			Utility.CreateUndoMarkerStart()
			Creator.CreateFromData(selected, InterpretedData)
			Utility.CreateUndoMarkerEnd()
		end
	end)

	Interface.OnCreateInstance(function(className, selected)
		if not selected or (not selected:IsA("GuiObject") and not selected:IsA("ScreenGui")) then
			return
		end

		local NewObject = Instance.new(className)
		NewObject.Name = className
		NewObject.Parent = selected
		SelectionService:Set({NewObject})
	end)

	Interface.OnConvertInstance(function(targetClassName, selected)
		if not selected then
			return
		end

		Converter.ConvertInstance(selected, targetClassName)
	end)

	SelectionService.SelectionChanged:Connect(function()
		local Selected = SelectionService:Get()
		local SelectedCount = Utility.GetDictionaryLength(Selected)

		if SelectedCount == 1 then
			SelectedInstance = Selected[1]
		else
			SelectedInstance = nil
		end

		if SelectedInstance and not SelectedInstance:IsA("GuiObject") and not SelectedInstance:IsA("ScreenGui") then
			SelectedInstance = nil
		end

		Interface.OnSelection(SelectedInstance)
	end)
end

return CorrectionHandler
