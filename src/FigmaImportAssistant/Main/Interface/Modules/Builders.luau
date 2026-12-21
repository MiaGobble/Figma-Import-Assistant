local Builders = {}

-- Constants
Builders.HalfWidth = UDim2.new(0.5, -4, 1, 0)
Builders.ThirdWidth = UDim2.new(1 / 3, -16 / 3, 1, 0)
const SETTING_TITLE_WIDTH = 184

-- Imports
local Packages = script.Parent.Parent.Parent.Parent.Packages
local Seam = require(Packages.Seam)
local Jian = require(Packages.Jian)

export type ButtonProperties = {
	Text : any,
	Active : any,
	Size : UDim2?,
	OnActivated : () -> (),
}

export type SettingOptionProperties = {
	Title : string,
	Description : string,
	Active : any,
	Value : any,
}

export type TextInputProperties = {
	Key : string,
	Title : string,
	Active : any,
	InputRefs : {[string] : any},
	Size : UDim2?,
}

export type SectionProperties = {
	Text : string,
	Children : {any},
	Parent : Instance?,
	DefaultOpen : boolean?,
}

export type CardProperties = {
	Children : {any},
	Color : Color3,
	Parent : Instance?,
	Visible : any,
	LayoutOrder : number?,
}

export type RowProperties = {
	Children : {any},
	Height : number?,
	Padding : number?,
	HorizontalAlignment : Enum.HorizontalAlignment?,
}

function Builders.RegisterInput(inputRefs : {[string] : any}, key : string, input : any) : any
	inputRefs[key] = input
	return input
end

function Builders.ReadText(inputRefs : {[string] : any}, key : string) : string
	local Ref = inputRefs[key]

	if not Ref then
		return ""
	end

	return Ref.Text or ""
end

function Builders.Row(scope : any, properties : RowProperties) : any
	local ChildList = {
		scope:New(Jian.ListLayout, {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = properties.HorizontalAlignment or Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, properties.Padding or 8),
		}),
	}

	for _, child in properties.Children do
		table.insert(ChildList, child)
	end

	return scope:New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, properties.Height or 30),
		[Seam.Children] = ChildList,
	})
end

function Builders.Card(scope : any, properties : CardProperties) : any
	return scope:New("Frame", {
		Parent = properties.Parent,
		BackgroundColor3 = properties.Color,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = if properties.Visible == nil then true else properties.Visible,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromScale(1, 0),
		LayoutOrder = properties.LayoutOrder or 0,
		[Seam.Children] = {
			scope:New("UICorner", {CornerRadius = UDim.new(0, 8)}),
			scope:New("UIPadding", {
				PaddingTop = UDim.new(0, 10),
				PaddingBottom = UDim.new(0, 10),
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 10),
			}),
			scope:New("UIListLayout", {
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			unpack(properties.Children),
		},
	})
end

function Builders.TextInput(scope : any, properties : TextInputProperties) : any
	return Builders.RegisterInput(properties.InputRefs, properties.Key, scope:New(Jian.TextBox, {
		Title = properties.Title,
		Size = properties.Size or Builders.HalfWidth,
		Active = properties.Active,
	}))
end

function Builders.SettingOption(scope : any, properties : SettingOptionProperties) : any
	return scope:New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 34),
		[Seam.Children] = {
			scope:New(Jian.ListLayout, {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Left,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
			}),
			scope:New(Jian.Checkbox, {
				Title = properties.Title,
				Size = UDim2.fromOffset(SETTING_TITLE_WIDTH, 16),
				Active = properties.Active,
				Value = properties.Value,
			}),
			scope:New(Jian.Text, {
				Text = properties.Description,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextColor3 = Color3.fromRGB(160, 160, 160),
				TextSize = 11,
				Size = UDim2.fromOffset(0, 44),
				[Seam.Children] = {
					scope:New("UIFlexItem", {FlexMode = Enum.UIFlexMode.Fill}),
				},
			}),
		},
	})
end

function Builders.Button(scope : any, properties : ButtonProperties) : any
	return scope:New(Jian.TextButton, {
		Text = properties.Text,
		Size = properties.Size or UDim2.fromScale(0.3, 1),
		Active = properties.Active,
		[Seam.OnEvent "Activated"] = properties.OnActivated,
	})
end

function Builders.Section(scope : any, properties : SectionProperties) : any
	return scope:New(Jian.ListSection, {
		Text = properties.Text,
		Parent = properties.Parent,
		DefaultOpen = properties.DefaultOpen == true,
		[Seam.Children] = properties.Children,
	})
end

function Builders.FullWidthButton(scope : any, text : any, active : any, onActivated : () -> (), height : number?) : any
	return Builders.Row(scope, {
		Height = height or 32,
		Children = {
			Builders.Button(scope, {
				Text = text,
				Active = active,
				Size = UDim2.fromScale(1, 1),
				OnActivated = onActivated,
			}),
		},
	})
end

function Builders.ChunkButtons(scope : any, entries : {{string}}, active : any, size : UDim2, onActivated : (className : string) -> (), chunkSize : number) : {any}
	local Rows = {}
	local Chunk = {}

	local function Flush()
		if #Chunk == 0 then
			return
		end

		table.insert(Rows, Builders.Row(scope, {
			Children = Chunk,
		}))
		Chunk = {}
	end

	for _, entry in entries do
		local ClassName = entry[1]
		local Label = entry[2]

		table.insert(Chunk, Builders.Button(scope, {
			Text = Label,
			Active = active,
			Size = size,
			OnActivated = function()
				onActivated(ClassName)
			end,
		}))

		if #Chunk >= chunkSize then
			Flush()
		end
	end

	Flush()
	return Rows
end

function Builders.SettingOptionRows(scope : any, options : {any}, settingValues : {[string] : any}, active : any) : {any}
	local Rows = {}

	for _, option in options do
		table.insert(Rows, Builders.SettingOption(scope, {
			Title = option.Title,
			Description = option.Description,
			Active = active,
			Value = settingValues[option.Key],
		}))
	end

	return Rows
end

return Builders
