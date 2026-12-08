local Builders = {}

-- Fill a BuildRow with default 8px gaps: 2-col / 3-col.
Builders.HalfWidth = UDim2.new(0.5, -4, 1, 0)
Builders.ThirdWidth = UDim2.new(1 / 3, -16 / 3, 1, 0)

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

function Builders.BuildRow(scope : any, seam : any, jian : any, children : {any}, height : number?, padding : number?, horizontalAlignment : Enum.HorizontalAlignment?) : any
	local ChildList = {
		scope:New(jian.ListLayout, {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = horizontalAlignment or Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, padding or 8),
		}),
	}

	for _, child in children do
		table.insert(ChildList, child)
	end

	return scope:New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height or 30),
		[seam.Children] = ChildList,
	})
end

function Builders.BuildTextInput(scope : any, inputRefs : {[string] : any}, jian : any, key : string, title : string, activeState : any, width : UDim2?) : any
	-- Default fills a 2-column BuildRow with 8px horizontal padding: 0.5*W - 4 each.
	return Builders.RegisterInput(inputRefs, key, scope:New(jian.TextBox, {
		Title = title,
		Size = width or Builders.HalfWidth,
		Active = activeState,
	}))
end

function Builders.BuildCheckbox(scope : any, jian : any, title : string, activeState : any, valueState : any, width : UDim2?) : any
	return scope:New(jian.Checkbox, {
		Title = title,
		-- Fixed height: Jian's check glyph scales with the control height.
		Size = width or UDim2.new(0.45, 0, 0, 18),
		Active = activeState,
		Value = valueState,
	})
end

function Builders.BuildSettingOption(scope : any, seam : any, jian : any, title : string, description : string, activeState : any, valueState : any) : any
	return scope:New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 34),
		[seam.Children] = {
			scope:New(jian.ListLayout, {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Left,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
			}),
			scope:New(jian.Checkbox, {
				Title = title,
				Size = UDim2.new(0.4, 0, 0, 16),
				Active = activeState,
				Value = valueState,
			}),
			scope:New(jian.Text, {
				Text = description,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextColor3 = Color3.fromRGB(160, 160, 160),
				TextSize = 11,
				Size = UDim2.new(0.58, -8, 1, 0),
			}),
		},
	})
end

function Builders.BuildButton(scope : any, seam : any, jian : any, text : any, activeState : any, width : UDim2?, callback : () -> ()) : any
	return scope:New(jian.TextButton, {
		Text = text,
		Size = width or UDim2.fromScale(0.3, 1),
		Active = activeState,
		[seam.OnEvent "Activated"] = callback,
	})
end

function Builders.BuildSection(scope : any, seam : any, jian : any, text : string, children : {any}, parent : Instance?, defaultOpen : boolean?) : any
	return scope:New(jian.ListSection, {
		Text = text,
		Parent = parent,
		DefaultOpen = defaultOpen == true,
		[seam.Children] = children,
	})
end

return Builders
