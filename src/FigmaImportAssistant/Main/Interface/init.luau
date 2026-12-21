local Interface = {}

-- Services
const SelectionService = game:GetService("Selection")
const RunService = game:GetService("RunService")

-- Imports
local Packages = script.Parent.Parent.Packages
local Seam = require(Packages.Seam)
local Jian = require(Packages.Jian)
local State = require(script.State)
local Data = require(script.Modules.Data)
local SmokeOpen = require(script.Parent.SmokeOpen)
local ImageMapper = require(script.Parent.ImageMapper)
local SyncSession = require(script.Parent.Sync.Session)
local ImportQueue = require(script.Parent.Sync.ImportQueue)
local LoadingOverlay = require(script.Components.LoadingOverlay)
local Welcome = require(script.Pages.Welcome)
local Home = require(script.Pages.Home)
local Editor = require(script.Pages.Editor)
local ImageMapping = require(script.Pages.ImageMapping)

-- Variables
local Scope = State.Scope
local Widget = nil
local ApplyCallbacks = {}
local AutoImportCallbacks = {}
local CreateInstanceCallbacks = {}
local ConvertInstanceCallbacks = {}

local function RunCallbacks(callbacks : {(...any) -> ()}, ...)
	for _, callback in callbacks do
		callback(...)
	end
end

local function RefreshQueueUi()
	local Pending = ImportQueue.GetPending()

	if not Pending then
		State.QueueVisible.Value = false
		State.QueueSummary.Value = ""
		State.QueueProgress.Value = 1
		return
	end

	local Summary = Pending.Payload._summary or {}
	State.QueueVisible.Value = true
	State.QueueSummary.Value = `{Summary.rootName or "Import"} · {Summary.nodeCount or 0} nodes · {Summary.imageCount or 0} images`
	State.QueueProgress.Value = ImportQueue.GetProgress()
end

local function RefreshSyncStatus()
	State.SyncStatusText.Value = SyncSession.GetStatus()
	State.IsSyncOff.Value = SyncSession.IsOff()
	State.IsConnected.Value = SyncSession.IsConnected()
	State.IsPaired.Value = SyncSession.IsPaired()
end

local function BuildPages()
	Scope:New(Jian.Background, {
		Parent = Widget,
	})

	local PageHost = Scope:New("Frame", {
		Parent = Widget,
		Name = "PageHost",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	})

	local HomePage = Scope:New("Frame", {
		Parent = PageHost,
		Name = "HomePage",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Position = Scope:Computed(function(use)
			return UDim2.fromScale(-use(State.PageMotion), 0)
		end),
		Active = State.IsHomeVisible,
	})

	local EditorPage = Scope:New("Frame", {
		Parent = PageHost,
		Name = "EditorPage",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Position = Scope:Computed(function(use)
			return UDim2.fromScale(1 - use(State.PageMotion), 0)
		end),
		Active = State.IsEditorVisible,
	})

	local ImageMappingPage = Scope:New("Frame", {
		Parent = PageHost,
		Name = "ImageMappingPage",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Position = Scope:Computed(function(use)
			return UDim2.fromScale(2 - use(State.PageMotion), 0)
		end),
		Active = State.IsImageMappingVisible,
	})

	Welcome.Mount(HomePage)
	Home.Mount(HomePage)
	Editor.Mount(EditorPage, {
		OnApply = function(...)
			RunCallbacks(ApplyCallbacks, ...)
		end,
		OnAutoImport = function(...)
			RunCallbacks(AutoImportCallbacks, ...)
		end,
		OnCreateInstance = function(...)
			RunCallbacks(CreateInstanceCallbacks, ...)
		end,
		OnConvertInstance = function(...)
			RunCallbacks(ConvertInstanceCallbacks, ...)
		end,
	})
	ImageMapping.Mount(ImageMappingPage)
	LoadingOverlay(Scope, Widget)
end

function Interface.Init()
	Widget = Scope:New(Jian.Widget, {
		WidgetId = "FigmaImportAssistant",
		Title = "Figma Importer Assistant",
		InitialDockState = Enum.InitialDockState.Float,
		InitialEnabled = true,
		OverridePreviousState = false,
		DefaultWidth = 360,
		DefaultHeight = 560,
		MinimumWidth = 320,
		MinimumHeight = 400,
	})

	BuildPages()

	State.BindSettingObservers(function()
		State.SyncSettingValuesToStore()
		SyncSession.PushSettings()
	end)
	State.SyncSettingValuesToStore()
	SmokeOpen(Widget)

	Seam.OnChanged(State.ViewMode, function()
		local Mode = State.ViewMode.Value
		State.PageProgress.Value = State.GetPageIndex(Mode)
		ImageMapper.SetActive(Mode == "imageMapping")
	end)

	RefreshSyncStatus()
	SyncSession.OnStatusChanged(RefreshSyncStatus)

	SyncSession.OnSettingsChanged(function(settings)
		for key, value in settings do
			State.SettingValues[key].Value = value
		end
	end)

	ImportQueue.OnChanged(function()
		RefreshQueueUi()
	end)

	State.EnsureSpinnerLoop()

	RunService.Heartbeat:Connect(function()
		local Pending = ImportQueue.GetPending()

		if not Pending then
			return
		end

		State.QueueProgress.Value = ImportQueue.GetProgress()

		if ImportQueue.GetRemainingSeconds() <= 0 then
			local Ok, Err = pcall(function()
				SyncSession.DeclinePending("expired")
			end)

			if not Ok then
				warn(Err)
			end
		end
	end)

	Scope:New(SelectionService, {
		[Seam.OnEvent "SelectionChanged"] = function()
			local Selection = SelectionService:Get()

			if #Selection ~= 1 then
				State.CurrentSelectedInstance.Value = nil
				Data.ApplySelectionToInputs(nil, State.InputRefs, State.SettingValues)
				return
			end

			local SelectedObject = Selection[1]

			if SelectedObject:IsA("GuiObject") or SelectedObject:IsA("ScreenGui") then
				State.CurrentSelectedInstance.Value = SelectedObject
				Data.ApplySelectionToInputs(SelectedObject, State.InputRefs, State.SettingValues)
				return
			end

			State.CurrentSelectedInstance.Value = nil
			Data.ApplySelectionToInputs(nil, State.InputRefs, State.SettingValues)
		end,
	})
end

function Interface.GetWidget() : Instance?
	return Widget
end

function Interface.ToggleVisibility()
	if not Widget then
		return
	end

	Widget.Enabled = not Widget.Enabled
end

function Interface.OnApply(callback : (...any) -> ())
	table.insert(ApplyCallbacks, callback)
end

function Interface.OnAutoImport(callback : (...any) -> ())
	table.insert(AutoImportCallbacks, callback)
end

function Interface.OnCreateInstance(callback : (...any) -> ())
	table.insert(CreateInstanceCallbacks, callback)
end

function Interface.OnConvertInstance(callback : (...any) -> ())
	table.insert(ConvertInstanceCallbacks, callback)
end

function Interface.OnSelection(selectedInstance : Instance?)
	State.CurrentSelectedInstance.Value = selectedInstance
	Data.ApplySelectionToInputs(selectedInstance, State.InputRefs, State.SettingValues)
end

return Interface
