local State = {}

-- Constants
const LOADING_SPINNER_IMAGE = "rbxassetid://17766445911"
const SPINNER_SECONDS_PER_TURN = 0.75
const PAGE_INDEX = {
	home = 0,
	editor = 1,
	imageMapping = 2,
}

-- Imports
local Packages = script.Parent.Parent.Parent.Packages
local Seam = require(Packages.Seam)
local SettingsStore = require(script.Parent.Parent.Sync.SettingsStore)

-- Variables
local Scope = Seam.Scope(Seam)
local SpinnerHost : Frame? = nil
local IsSpinnerSpinning = false

State.Scope = Scope
State.ViewMode = Scope:Value("home")
State.PageProgress = Scope:Value(0)
State.PageMotion = Scope:Spring(State.PageProgress, 30, 0.8)
State.CurrentSelectedInstance = Scope:Value(nil)
State.SyncStatusText = Scope:Value("Disconnected")
State.SyncConnectButtonText = Scope:Value("Connect to Sync")
State.QueueVisible = Scope:Value(false)
State.QueueSummary = Scope:Value("")
State.QueueProgress = Scope:Value(1)
State.IsLoadingBusy = Scope:Value(false)
State.LoadingMessage = Scope:Value("Loading…")
State.IsAlwaysEnabled = Scope:Value(true)
State.InputRefs = {}
State.SettingValues = {}

for key, defaultValue in SettingsStore.GetDefaults() do
	State.SettingValues[key] = Scope:Value(defaultValue)
end

State.SettingValues.ClipDescendants = Scope:Value(true)

local function IsSyncWaitingStatus(status : string) : boolean
	return string.find(status, "Connecting", 1, true) ~= nil
		or string.find(status, "Waiting for Figma", 1, true) ~= nil
end

local function IsLoadingActive() : boolean
	return State.IsLoadingBusy.Value == true or IsSyncWaitingStatus(State.SyncStatusText.Value)
end

State.IsHomeVisible = Scope:Computed(function(use)
	return use(State.ViewMode) == "home"
end)

State.IsEditorVisible = Scope:Computed(function(use)
	return use(State.ViewMode) == "editor"
end)

State.IsImageMappingVisible = Scope:Computed(function(use)
	return use(State.ViewMode) == "imageMapping"
end)

State.IsLoadingOverlayVisible = Scope:Computed(function(use)
	return use(State.IsLoadingBusy) == true or IsSyncWaitingStatus(use(State.SyncStatusText))
end)

State.LoadingOverlayText = Scope:Computed(function(use)
	if use(State.IsLoadingBusy) == true then
		local Message = use(State.LoadingMessage)

		if type(Message) == "string" and Message ~= "" then
			return Message
		end

		return "Loading…"
	end

	return use(State.SyncStatusText)
end)

local function CanAutoImportInto(selected : Instance?) : boolean
	if not selected then
		return false
	end

	if selected:IsA("ScreenGui") then
		return true
	end

	return selected:IsA("GuiObject") and selected:FindFirstAncestorWhichIsA("ScreenGui") ~= nil
end

State.IsDefaultElementEnabled = Scope:Computed(function(use)
	return use(State.CurrentSelectedInstance) ~= nil
end)

State.IsAnyUIObjectElementEnabled = Scope:Computed(function(use)
	local Selected = use(State.CurrentSelectedInstance)
	return Selected ~= nil and (Selected:IsA("GuiObject") or Selected:IsA("ScreenGui"))
end)

State.IsAutoImportElementEnabled = Scope:Computed(function(use)
	return CanAutoImportInto(use(State.CurrentSelectedInstance))
end)

State.ShowNoSelectionWarning = Scope:Computed(function(use)
	return use(State.CurrentSelectedInstance) == nil
end)

State.ShowAutoImportWarning = Scope:Computed(function(use)
	return not CanAutoImportInto(use(State.CurrentSelectedInstance))
end)

function State.GetPageIndex(mode : string) : number
	return PAGE_INDEX[mode] or 0
end

function State.SetView(mode : string)
	State.ViewMode.Value = mode
end

function State.EnsureSpinnerLoop()
	if IsSpinnerSpinning then
		return
	end

	IsSpinnerSpinning = true

	task.spawn(function()
		while IsSpinnerSpinning do
			local Delta = task.wait()

			if SpinnerHost and IsLoadingActive() then
				SpinnerHost.Rotation += (Delta / SPINNER_SECONDS_PER_TURN) * 360

				if SpinnerHost.Rotation >= 360 or SpinnerHost.Rotation <= -360 then
					SpinnerHost.Rotation %= 360
				end
			end
		end
	end)
end

function State.SetSpinnerHost(host : Frame?)
	SpinnerHost = host
end

function State.GetSpinnerImage() : string
	return LOADING_SPINNER_IMAGE
end

function State.IsLoadingActive() : boolean
	return IsLoadingActive()
end

function State.BeginLoading(message : string)
	State.LoadingMessage.Value = message
	State.IsLoadingBusy.Value = true
	State.EnsureSpinnerLoop()
end

function State.EndLoading()
	State.IsLoadingBusy.Value = false
end

function State.RunWithLoading(message : string, callback : () -> ())
	State.BeginLoading(message)
	local Ok, Err = pcall(callback)
	State.EndLoading()

	if not Ok then
		error(Err)
	end
end

function State.SyncSettingValuesToStore()
	local Map = {}

	for key, valueState in State.SettingValues do
		if key == "ClipDescendants" then
			continue
		end

		Map[key] = valueState.Value == true
	end

	SettingsStore.SetMany(Map)
end

function State.BindSettingObservers(onChanged : () -> ())
	for key, valueState in State.SettingValues do
		if key == "ClipDescendants" then
			continue
		end

		Seam.OnChanged(valueState, onChanged)
	end
end

return State
