-- Constants
const GUIDE_URL = "https://devforum.roblox.com/t/2961561"

-- Imports
local Packages = script.Parent.Parent.Parent.Parent.Packages
local Jian = require(Packages.Jian)
local State = require(script.Parent.Parent.State)

local function SelectAllText(textBox : TextBox)
	textBox.SelectionStart = 1
	textBox.CursorPosition = #textBox.Text + 1
end

return function(scope : any, layoutOrder : number) : TextBox
	local GuideLink = scope:New(Jian.TextBox, {
		Active = State.IsAlwaysEnabled,
		Text = GUIDE_URL,
		TextEditable = false,
		ClearTextOnFocus = false,
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = layoutOrder,
	})

	-- Select on release: Studio moves the cursor to the click position after Focused fires.
	GuideLink.InputEnded:Connect(function(input : InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end

		task.defer(SelectAllText, GuideLink)
	end)

	return GuideLink
end
