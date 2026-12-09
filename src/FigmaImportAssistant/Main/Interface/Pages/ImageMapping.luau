local ImageMapping = {}

-- Imports
local State = require(script.Parent.Parent.State)
local Builders = require(script.Parent.Parent.Modules.Builders)
local ImageMapper = require(script.Parent.Parent.Parent.ImageMapper)

function ImageMapping.Mount(parent : Instance)
	local Scope = State.Scope

	local Root = Scope:New("Frame", {
		Parent = parent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	})

	local BackRow = Builders.FullWidthButton(Scope, "Back to Editor", State.IsAlwaysEnabled, function()
		State.SetView("editor")
	end, 28)
	BackRow.Parent = Root
	BackRow.Position = UDim2.fromOffset(8, 8)
	BackRow.Size = UDim2.new(1, -16, 0, 28)

	local ListHost = Scope:New("Frame", {
		Parent = Root,
		Name = "ImageMappingListHost",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44),
	})

	ImageMapper.Mount(ListHost)
end

return ImageMapping
