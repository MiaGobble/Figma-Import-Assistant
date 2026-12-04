local Builders = {}

export type SectionConfig = {
	OpenByDefault : boolean?,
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

function Builders.BuildRow(scope : any, seam : any, jian : any, children : {any}, height : number?, padding : number?) : any
	local ChildList = {
		scope:New(jian.ListLayout, {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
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
	return Builders.RegisterInput(inputRefs, key, scope:New(jian.TextBox, {
		Title = title,
		Size = width or UDim2.fromScale(0.45, 1),
		Active = activeState,
	}))
end

function Builders.BuildCheckbox(scope : any, jian : any, title : string, activeState : any, valueState : any, width : UDim2?) : any
	return scope:New(jian.Checkbox, {
		Title = title,
		Size = width or UDim2.fromScale(0.45, 1),
		Active = activeState,
		Value = valueState,
	})
end

function Builders.BuildButton(scope : any, seam : any, jian : any, text : string, activeState : any, width : UDim2?, callback : () -> ()) : any
	return scope:New(jian.TextButton, {
		Text = text,
		Size = width or UDim2.fromScale(0.3, 1),
		Active = activeState,
		[seam.OnEvent "Activated"] = callback,
	})
end

function Builders.BuildSection(scope : any, seam : any, jian : any, text : string, children : {any}, parent : Instance?, config : SectionConfig?) : any
	return scope:New(jian.ListSection, {
		Text = text,
		Parent = parent,
		OpenByDefault = if config then config.OpenByDefault else nil,
		[seam.Children] = children,
	})
end

return Builders
