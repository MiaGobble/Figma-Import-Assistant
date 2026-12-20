-- Services
const RunService = game:GetService("RunService")

if RunService:IsRunning() then
	return
end

-- Imports
local Packages = script.Parent.Packages
local Seam = require(Packages.Seam)
local Jian = require(Packages.Jian)
local Interface = require(script.Interface)
local CorrectionHandler = require(script.CorrectionHandler)
local ImageMapper = require(script.ImageMapper)
local SyncSession = require(script.Sync.Session)

local function Init()
	local Scope = Seam.Scope(Seam)

	local Toolbar = Scope:New(Jian.Toolbar, {
		Name = "Figma Importer Assistant",
	})

	local Button = Scope:New(Jian.ToolbarButton, {
		Toolbar = Toolbar,
		Active = true,
		ToolTip = "Open Figma Importer Assistant",
		Image = "rbxassetid://17426758390",
		Name = "Open",
	})

	Interface.Init()
	ImageMapper.Init()
	CorrectionHandler.Init()
	SyncSession.Start()

	Button.Click:Connect(function()
		Interface.ToggleVisibility()
	end)

	plugin.Unloading:Connect(SyncSession.Stop)
end

Init()
