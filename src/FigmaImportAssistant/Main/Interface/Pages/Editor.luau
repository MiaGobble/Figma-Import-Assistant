local Editor = {}

-- Imports
local Packages = script.Parent.Parent.Parent.Parent.Packages
local Seam = require(Packages.Seam)
local Jian = require(Packages.Jian)
local State = require(script.Parent.Parent.State)
local Builders = require(script.Parent.Parent.Modules.Builders)
local SettingCatalog = require(script.Parent.Parent.Modules.SettingCatalog)
local Data = require(script.Parent.Parent.Modules.Data)

-- Types extended
export type Callbacks = {
	OnApply : (...any) -> (),
	OnAutoImport : (...any) -> (),
	OnCreateInstance : (className : string, selected : Instance?) -> (),
	OnConvertInstance : (className : string, selected : Instance?) -> (),
}

function Editor.Mount(parent : Instance, callbacks : Callbacks)
	local Scope = State.Scope
	local InputRefs = State.InputRefs
	local SettingValues = State.SettingValues

	local ScrollingList = Scope:New(Jian.ScrollingList, {
		Parent = parent,
	})

	Scope:New(Jian.Padding, {
		Parent = ScrollingList,
	})

	Builders.FullWidthButton(Scope, "Back to Home", State.IsAlwaysEnabled, function()
		State.SetView("home")
	end, 28).Parent = ScrollingList

	Scope:New(Jian.Text, {
		Parent = ScrollingList,
		Visible = State.ShowNoSelectionWarning,
		Active = State.IsDefaultElementEnabled,
		Text = "Select a UI object (ScreenGui or GuiObject) to start using the plugin.",
		TextColor3 = Color3.fromRGB(255, 170, 40),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 36),
	})

	local PropertyChildren = {}

	for _, row in SettingCatalog.GetPropertyRows() do
		local Inputs = {}

		for _, field in row do
			local Key = field[1]
			local Title = field[2]
			local Active = if Key == "Width" or Key == "Height" or Key == "Name"
				then State.IsDefaultElementEnabled
				else State.IsAnyUIObjectElementEnabled

			table.insert(Inputs, Builders.TextInput(Scope, {
				Key = Key,
				Title = Title,
				Active = Active,
				InputRefs = InputRefs,
			}))
		end

		table.insert(PropertyChildren, Builders.Row(Scope, {
			Children = Inputs,
		}))
	end

	Builders.Section(Scope, {
		Text = "Figma Properties",
		Children = PropertyChildren,
		Parent = ScrollingList,
		DefaultOpen = true,
	})

	Builders.Section(Scope, {
		Text = "Settings",
		Children = Builders.SettingOptionRows(Scope, SettingCatalog.GetEditorOptions(), SettingValues, State.IsAnyUIObjectElementEnabled),
		Parent = ScrollingList,
		DefaultOpen = true,
	})

	Builders.Section(Scope, {
		Text = "Instance Building",
		Children = Builders.ChunkButtons(Scope, SettingCatalog.GetCreateTypes(), State.IsDefaultElementEnabled, Builders.ThirdWidth, function(className)
			callbacks.OnCreateInstance(className, State.CurrentSelectedInstance.Value)
		end, 3),
		Parent = ScrollingList,
	})

	local ConvertEntries = SettingCatalog.GetConvertTypes()
	local ConvertChildren = Builders.ChunkButtons(
		Scope,
		table.move(ConvertEntries, 1, 6, 1, {}),
		State.IsAnyUIObjectElementEnabled,
		Builders.ThirdWidth,
		function(className)
			callbacks.OnConvertInstance(className, State.CurrentSelectedInstance.Value)
		end,
		3
	)

	table.insert(ConvertChildren, Builders.Row(Scope, {
		Children = {
			Builders.Button(Scope, {
				Text = ConvertEntries[7][2],
				Active = State.IsAnyUIObjectElementEnabled,
				Size = Builders.HalfWidth,
				OnActivated = function()
					callbacks.OnConvertInstance(ConvertEntries[7][1], State.CurrentSelectedInstance.Value)
				end,
			}),
			Builders.Button(Scope, {
				Text = ConvertEntries[8][2],
				Active = State.IsAnyUIObjectElementEnabled,
				Size = Builders.HalfWidth,
				OnActivated = function()
					callbacks.OnConvertInstance(ConvertEntries[8][1], State.CurrentSelectedInstance.Value)
				end,
			}),
		},
	}))

	Builders.Section(Scope, {
		Text = "Convert Selected",
		Children = ConvertChildren,
		Parent = ScrollingList,
	})

	Builders.Section(Scope, {
		Text = "Image Mapping",
		Children = {
			Builders.FullWidthButton(Scope, "Open Image Mapping", State.IsAnyUIObjectElementEnabled, function()
				State.SetView("imageMapping")
			end),
		},
		Parent = ScrollingList,
	})

	InputRefs.ImportJSON = Scope:New("TextBox", {
		MultiLine = true,
		ClearTextOnFocus = false,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		PlaceholderText = "Paste export JSON here...",
		Size = UDim2.new(1, 0, 0, 100),
		Text = "",
		BackgroundColor3 = Color3.fromRGB(50, 50, 50),
		TextColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		Font = Enum.Font.BuilderSans,
		TextSize = 14,
		Active = State.IsAutoImportElementEnabled,
		Interactable = State.IsAutoImportElementEnabled,
		[Seam.Children] = {
			Scope:New("UIPadding", {
				PaddingTop = UDim.new(0, 4),
				PaddingBottom = UDim.new(0, 4),
				PaddingLeft = UDim.new(0, 6),
				PaddingRight = UDim.new(0, 6),
			}),
			Scope:New("UICorner", {CornerRadius = UDim.new(0, 6)}),
			Scope:New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Color3.fromRGB(40, 40, 40),
			}),
		},
	})

	local AutoImportChildren = {
		Scope:New(Jian.Text, {
			Visible = State.ShowAutoImportWarning,
			Active = State.IsAutoImportElementEnabled,
			Text = "Opportunistic import needs a ScreenGui or a GuiObject under one.",
			TextColor3 = Color3.fromRGB(255, 170, 40),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 24),
		}),
	}

	for _, row in Builders.SettingOptionRows(Scope, SettingCatalog.GetSyncOptions(), SettingValues, State.IsAutoImportElementEnabled) do
		table.insert(AutoImportChildren, row)
	end

	table.insert(AutoImportChildren, InputRefs.ImportJSON)
	table.insert(AutoImportChildren, Builders.FullWidthButton(Scope, "Import Now", State.IsAutoImportElementEnabled, function()
		local Ok, Err = pcall(function()
			State.RunWithLoading("Importing…", function()
				Data.ApplyImportSettingsToRoot(Seam, State.CurrentSelectedInstance.Value, SettingValues)
				callbacks.OnAutoImport(Builders.ReadText(InputRefs, "ImportJSON"), State.CurrentSelectedInstance.Value)
				InputRefs.ImportJSON.Text = ""
			end)
		end)

		if not Ok then
			warn(Err)
		end
	end))

	Builders.Section(Scope, {
		Text = "Opportunistic Import",
		Children = AutoImportChildren,
		Parent = ScrollingList,
	})

	Scope:New(Jian.TextButton, {
		Parent = ScrollingList,
		Size = UDim2.new(1, 0, 0, 30),
		Text = "Apply Changes",
		Active = State.IsDefaultElementEnabled,
		[Seam.OnEvent "Activated"] = function()
			local Selected = State.CurrentSelectedInstance.Value

			if not Selected then
				return
			end

			local ApplyData = Data.CollectApplyData(Selected, function(key)
				return Builders.ReadText(InputRefs, key)
			end, SettingValues)
			callbacks.OnApply(ApplyData, Selected)
		end,
	})
end

return Editor
