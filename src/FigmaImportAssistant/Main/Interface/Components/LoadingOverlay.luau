-- Imports
local Packages = script.Parent.Parent.Parent.Parent.Packages
local Seam = require(Packages.Seam)
local Jian = require(Packages.Jian)
local State = require(script.Parent.Parent.State)

local function LoadingOverlay(scope : any, parent : Instance)
	local SpinnerHost = scope:New("Frame", {
		Name = "SpinnerHost",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -24),
		Size = UDim2.fromOffset(48, 48),
		Rotation = 0,
		ZIndex = 101,
		[Seam.Children] = {
			scope:New("ImageLabel", {
				Name = "Spinner",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 1),
				Image = State.GetSpinnerImage(),
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 102,
			}),
		},
	})

	State.SetSpinnerHost(SpinnerHost)

	return scope:New("Frame", {
		Parent = parent,
		Name = "LoadingOverlay",
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 100,
		Visible = State.IsLoadingOverlayVisible,
		Active = State.IsLoadingOverlayVisible,
		[Seam.Children] = {
			SpinnerHost,
			scope:New(Jian.Text, {
				Text = State.LoadingOverlayText,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextColor3 = Color3.fromRGB(230, 230, 230),
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0.5, 36),
				Size = UDim2.new(1, -32, 0, 40),
				ZIndex = 101,
			}),
		},
	})
end

return LoadingOverlay
