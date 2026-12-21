local Welcome = {}

-- Constants
const LOGO_IMAGE = "rbxassetid://138134367697202"

-- Imports
local Packages = script.Parent.Parent.Parent.Parent.Packages
local Seam = require(Packages.Seam)
local Jian = require(Packages.Jian)
local State = require(script.Parent.Parent.State)
local Builders = require(script.Parent.Parent.Modules.Builders)
local GuideLink = require(script.Parent.Parent.Components.GuideLink)

function Welcome.Mount(parent : Instance)
	local Scope = State.Scope

	local OpenEditorButton = Builders.FullWidthButton(Scope, "Open Editor", State.IsAlwaysEnabled, function()
		State.SetView("editor")
	end)
	OpenEditorButton.LayoutOrder = 2

	local WelcomeList = Scope:New(Jian.ScrollingList, {
		Parent = parent,
		Name = "Welcome",
		Visible = State.IsSyncOff,
		[Seam.Children] = {
			Scope:New(Jian.Padding, {}),
			Scope:New("ImageLabel", {
				BackgroundTransparency = 1,
				Image = LOGO_IMAGE,
				ScaleType = Enum.ScaleType.Fit,
				Size = UDim2.fromOffset(96, 96),
				LayoutOrder = 1,
			}),
			Scope:New(Jian.Text, {
				Text = "Welcome to Figma Importer Assistant!",
				TextWrapped = true,
				Font = Enum.Font.BuilderSansBold,
				TextSize = 18,
				LayoutOrder = 2,
			}),
			Scope:New(Jian.Text, {
				Text = "You need to download and enable the sync host to use all features. Visit the below link to learn more:",
				TextWrapped = true,
				TextColor3 = Color3.fromRGB(180, 180, 180),
				LayoutOrder = 3,
			}),
			GuideLink(Scope, 4),
			Scope:New("Frame", {
				BackgroundColor3 = Color3.fromRGB(45, 45, 45),
				BorderSizePixel = 0,
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.fromScale(1, 0),
				LayoutOrder = 5,
				[Seam.Children] = {
					Scope:New("UICorner", {CornerRadius = UDim.new(0, 8)}),
					Scope:New("UIPadding", {
						PaddingTop = UDim.new(0, 12),
						PaddingBottom = UDim.new(0, 12),
						PaddingLeft = UDim.new(0, 12),
						PaddingRight = UDim.new(0, 12),
					}),
					Scope:New("UIListLayout", {
						Padding = UDim.new(0, 10),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Scope:New(Jian.Text, {
						Text = "Not using sync mode right now? Open the editor and use opportunistic mode.",
						TextWrapped = true,
						TextColor3 = Color3.fromRGB(180, 180, 180),
						TextSize = 12,
						LayoutOrder = 1,
					}),
					OpenEditorButton,
				},
			}),
		},
	})

	Scope:New(WelcomeList:FindFirstChildOfClass("UIListLayout"), {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
end

return Welcome
