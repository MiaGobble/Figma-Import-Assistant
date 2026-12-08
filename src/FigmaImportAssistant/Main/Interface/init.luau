local Interface = {}

-- Services
const SelectionService = game:GetService("Selection")
const RunService = game:GetService("RunService")

-- Imports
local Packages = script.Parent.Parent.Packages
local Seam = require(Packages.Seam)
local Jian = require(Packages.Jian)
local Builders = require(script.Modules.Builders)
local Data = require(script.Modules.Data)
local SmokeOpen = require(script.Parent.SmokeOpen)
local ImageMapper = require(script.Parent.ImageMapper)
local SyncSession = require(script.Parent.Sync.Session)
local SyncClient = require(script.Parent.Sync.Client)
local ImportQueue = require(script.Parent.Sync.ImportQueue)
local SettingsStore = require(script.Parent.Sync.SettingsStore)
local Protocol = require(script.Parent.Sync.Protocol)

-- Variables
local Scope = Seam.Scope(Seam)
local Widget = nil
local CurrentSelectedInstance = Scope:Value(nil)
local ViewMode = Scope:Value("home") -- home | editor | imageMapping
local SyncStatusText = Scope:Value("Disconnected")
local SyncConnectButtonText = Scope:Value("Connect to Sync")
local QueueVisible = Scope:Value(false)
local QueueSummary = Scope:Value("")
local QueueProgress = Scope:Value(1)
local ApplyCallbacks = {}
local AutoImportCallbacks = {}
local CreateInstanceCallbacks = {}
local ConvertInstanceCallbacks = {}
local InputRefs = {}

local SettingValues = {
	KeepAspectRatio = Scope:Value(true),
	ClipDescendants = Scope:Value(true),
	ClipImportedFrames = Scope:Value(true),
	RoundedFramesAsCanvasGroups = Scope:Value(true),
	ImportFramesAsFrames = Scope:Value(true),
	ImportTextAsText = Scope:Value(true),
	ScaleText = Scope:Value(true),
	ImportStrokesAsUIStroke = Scope:Value(true),
	ApplyBackgroundColor = Scope:Value(true),
	ApplyAutoLayout = Scope:Value(true),
	RespectCornerRadius = Scope:Value(true),
	RespectFrameOpacity = Scope:Value(true),
	DefaultMiddleAnchor = Scope:Value(true),
	TopLevelConstraints = Scope:Value(true),
	UseUIShadows = Scope:Value(true),
	UseUIGradients = Scope:Value(true),
	AutoApproveSyncRequests = Scope:Value(false),
}

local AlwaysEnabled = Scope:Value(true)

local function PageIndexForMode(mode : string) : number
	if mode == "imageMapping" then
		return 2
	end

	if mode == "editor" then
		return 1
	end

	return 0
end

local IsHomeVisible = Scope:Computed(function(Use)
	return Use(ViewMode) == "home"
end)

local IsEditorVisible = Scope:Computed(function(Use)
	return Use(ViewMode) == "editor"
end)

local IsImageMappingVisible = Scope:Computed(function(Use)
	return Use(ViewMode) == "imageMapping"
end)

-- 0 = home, 1 = editor, 2 = image mapping. Springs drive slide transitions.
local PageProgress = Scope:Value(0)
local PageMotion = Scope:Spring(PageProgress, 30, 0.8)

local function SetView(mode : string)
	ViewMode.Value = mode
end

Seam.OnChanged(ViewMode, function()
	local Mode = ViewMode.Value
	PageProgress.Value = PageIndexForMode(Mode)
	ImageMapper.SetActive(Mode == "imageMapping")
end)

local LoadingBusy = Scope:Value(false)
local LoadingMessage = Scope:Value("Loading…")
local SpinnerHost : Frame? = nil
local SpinnerSpinning = false
const LoadingSpinnerImage = "rbxassetid://17766445911"
const SpinnerSecondsPerTurn = 0.75

local function IsSyncWaitingStatus(status : string) : boolean
	return string.find(status, "Connecting", 1, true) ~= nil
		or string.find(status, "Waiting for Figma", 1, true) ~= nil
end

local function IsLoadingActive() : boolean
	return LoadingBusy.Value == true or IsSyncWaitingStatus(SyncStatusText.Value)
end

local IsLoadingOverlayVisible = Scope:Computed(function(Use)
	return Use(LoadingBusy) == true or IsSyncWaitingStatus(Use(SyncStatusText))
end)

local LoadingOverlayText = Scope:Computed(function(Use)
	if Use(LoadingBusy) == true then
		local Message = Use(LoadingMessage)

		if type(Message) == "string" and Message ~= "" then
			return Message
		end

		return "Loading…"
	end

	return Use(SyncStatusText)
end)

local function EnsureSpinnerLoop()
	if SpinnerSpinning then
		return
	end

	SpinnerSpinning = true

	task.spawn(function()
		while SpinnerSpinning do
			local Delta = task.wait()

			if SpinnerHost and IsLoadingActive() then
				SpinnerHost.Rotation += (Delta / SpinnerSecondsPerTurn) * 360

				if SpinnerHost.Rotation >= 360 or SpinnerHost.Rotation <= -360 then
					SpinnerHost.Rotation %= 360
				end
			end
		end
	end)
end

local function BeginLoading(message : string)
	LoadingMessage.Value = message
	LoadingBusy.Value = true
	EnsureSpinnerLoop()
end

local function EndLoading()
	LoadingBusy.Value = false
end

local function RunWithLoading(message : string, callback : () -> ())
	BeginLoading(message)
	local Ok, Err = pcall(callback)
	EndLoading()

	if not Ok then
		error(Err)
	end
end

local IsDefaultElementEnabled = Scope:Computed(function(Use)
	return Use(CurrentSelectedInstance) ~= nil
end)

local IsAnyUIObjectElementEnabled = Scope:Computed(function(Use)
	local Selected = Use(CurrentSelectedInstance)
	return Selected ~= nil and (Selected:IsA("GuiObject") or Selected:IsA("ScreenGui"))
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

local IsAutoImportElementEnabled = Scope:Computed(function(Use)
	return CanAutoImportInto(Use(CurrentSelectedInstance))
end)

local ShowNoSelectionWarning = Scope:Computed(function(Use)
	return Use(CurrentSelectedInstance) == nil
end)

local ShowAutoImportWarning = Scope:Computed(function(Use)
	return not CanAutoImportInto(Use(CurrentSelectedInstance))
end)

local function RunCallbacks(callbacks : {(...any) -> ()}, ...)
	for _, callback in callbacks do
		callback(...)
	end
end

local function SyncSettingValuesToStore()
	SettingsStore.SetMany({
		KeepAspectRatio = SettingValues.KeepAspectRatio.Value == true,
		ClipImportedFrames = SettingValues.ClipImportedFrames.Value == true,
		RoundedFramesAsCanvasGroups = SettingValues.RoundedFramesAsCanvasGroups.Value == true,
		ImportFramesAsFrames = SettingValues.ImportFramesAsFrames.Value == true,
		ImportTextAsText = SettingValues.ImportTextAsText.Value == true,
		ScaleText = SettingValues.ScaleText.Value == true,
		ImportStrokesAsUIStroke = SettingValues.ImportStrokesAsUIStroke.Value == true,
		ApplyBackgroundColor = SettingValues.ApplyBackgroundColor.Value == true,
		ApplyAutoLayout = SettingValues.ApplyAutoLayout.Value == true,
		RespectCornerRadius = SettingValues.RespectCornerRadius.Value == true,
		RespectFrameOpacity = SettingValues.RespectFrameOpacity.Value == true,
		DefaultMiddleAnchor = SettingValues.DefaultMiddleAnchor.Value == true,
		TopLevelConstraints = SettingValues.TopLevelConstraints.Value == true,
		UseUIShadows = SettingValues.UseUIShadows.Value == true,
		UseUIGradients = SettingValues.UseUIGradients.Value == true,
		AutoApproveSyncRequests = SettingValues.AutoApproveSyncRequests.Value == true,
	})
	SyncSession.PushSettings()
end

local function BindSettingObservers()
	for key, valueState in SettingValues do
		if key == "ClipDescendants" then
			continue
		end

		Seam.OnChanged(valueState, function()
			SyncSettingValuesToStore()
		end)
	end
end

local function BuildAutoImportSettingsRows(enabledState)
	local Options = {
		{
			Title = "Infer Aspect Ratio",
			Description = "Adds aspect-ratio constraints from Figma size.",
			Value = SettingValues.KeepAspectRatio,
		},
		{
			Title = "Default Middle Anchor",
			Description = "Uses 0.5, 0.5 anchors (helps rotated / centered layouts).",
			Value = SettingValues.DefaultMiddleAnchor,
		},
		{
			Title = "Top-Level Constraints",
			Description = "Only applies aspect ratio and middle anchor to the import root, not children.",
			Value = SettingValues.TopLevelConstraints,
		},
		{
			Title = "Infer Frames",
			Description = "FRAME / GROUP nodes become Frame instead of ImageLabel.",
			Value = SettingValues.ImportFramesAsFrames,
		},
		{
			Title = "Infer Text",
			Description = "TEXT nodes become TextLabel instead of ImageLabel.",
			Value = SettingValues.ImportTextAsText,
		},
		{
			Title = "Scale Text",
			Description = "Sets TextScaled and vertical padding so text fits the box.",
			Value = SettingValues.ScaleText,
		},
		{
			Title = "Infer Opacity",
			Description = "Applies Figma fill / layer opacity to backgrounds.",
			Value = SettingValues.RespectFrameOpacity,
		},
		{
			Title = "Infer Strokes",
			Description = "Creates UIStroke from visible Figma strokes.",
			Value = SettingValues.ImportStrokesAsUIStroke,
		},
		{
			Title = "Infer Color",
			Description = "Applies solid fill color as BackgroundColor3.",
			Value = SettingValues.ApplyBackgroundColor,
		},
		{
			Title = "Infer Layout",
			Description = "Builds UIListLayout and padding from Figma auto layout.",
			Value = SettingValues.ApplyAutoLayout,
		},
		{
			Title = "Infer Corners",
			Description = "Creates UICorner (uniform or per-corner radii).",
			Value = SettingValues.RespectCornerRadius,
		},
		{
			Title = "Clip Frames",
			Description = "Sets ClipsDescendants from Figma clip / rounded hosts.",
			Value = SettingValues.ClipImportedFrames,
		},
		{
			Title = "Rounded As CanvasGroup",
			Description = "Upgrades rounded frames to CanvasGroup (still runs when shadowed).",
			Value = SettingValues.RoundedFramesAsCanvasGroups,
		},
		{
			Title = "UI Shadows",
			Description = "Maps Figma drop shadows to native UIShadow.",
			Value = SettingValues.UseUIShadows,
		},
		{
			Title = "Infer Gradients",
			Description = "Maps gradient fills to UIGradient.",
			Value = SettingValues.UseUIGradients,
		},
		{
			Title = "Auto-approve sync requests",
			Description = "Accepts sync imports immediately without the 15s queue.",
			Value = SettingValues.AutoApproveSyncRequests,
		},
	}

	local Rows = {}

	for _, option in Options do
		table.insert(
			Rows,
			Builders.BuildSettingOption(
				Scope,
				Seam,
				Jian,
				option.Title,
				option.Description,
				enabledState,
				option.Value
			)
		)
	end

	return Rows
end

local function BuildHome(parent)
	local HomeList = Scope:New(Jian.ScrollingList, {
		Parent = parent,
	})

	Scope:New(Jian.Padding, {
		Parent = HomeList,
	})

	Scope:New(Jian.Text, {
		Parent = HomeList,
		Text = "Figma Importer Assistant",
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 28),
		Font = Enum.Font.BuilderSansBold,
		TextSize = 18,
	})

	Scope:New(Jian.Text, {
		Parent = HomeList,
		Text = Scope:Computed(function(Use)
			return `Sync: {Use(SyncStatusText)}`
		end),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 24),
		TextColor3 = Color3.fromRGB(180, 180, 180),
	})

	local QueuePanel = Scope:New("Frame", {
		Parent = HomeList,
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(64, 64, 64),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = QueueVisible,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		[Seam.Children] = {
			Scope:New("UICorner", {CornerRadius = UDim.new(0, 8)}),
			Scope:New("UIPadding", {
				PaddingTop = UDim.new(0, 10),
				PaddingBottom = UDim.new(0, 10),
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 10),
			}),
			Scope:New("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Scope:New(Jian.Text, {
				Text = "Queued sync import",
				Size = UDim2.new(1, 0, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 1,
			}),
			Scope:New(Jian.Text, {
				Text = QueueSummary,
				Size = UDim2.new(1, 0, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.fromRGB(210, 210, 210),
				LayoutOrder = 2,
			}),
			Scope:New("Frame", {
				BackgroundColor3 = Color3.fromRGB(40, 40, 40),
				BorderSizePixel = 0,
				ClipsDescendants = true,
				Size = UDim2.new(1, 0, 0, 8),
				LayoutOrder = 3,
				[Seam.Children] = {
					Scope:New("UICorner", {CornerRadius = UDim.new(1, 0)}),
					Scope:New("Frame", {
						BackgroundColor3 = Color3.fromRGB(13, 153, 255),
						BorderSizePixel = 0,
						Size = Scope:Computed(function(Use)
							return UDim2.fromScale(Use(QueueProgress), 1)
						end),
						[Seam.Children] = {
							Scope:New("UICorner", {CornerRadius = UDim.new(1, 0)}),
						},
					}),
				},
			}),
		},
	})

	local QueueActions = Builders.BuildRow(Scope, Seam, Jian, {
		Builders.BuildButton(Scope, Seam, Jian, "Accept", AlwaysEnabled, Builders.HalfWidth, function()
			local Ok, Err = pcall(function()
				RunWithLoading("Importing…", function()
					SyncSession.AcceptPending()
				end)
			end)

			if not Ok then
				warn(Err)
			end
		end),
		Builders.BuildButton(Scope, Seam, Jian, "Decline", AlwaysEnabled, Builders.HalfWidth, function()
			SyncSession.DeclinePending("declined")
		end),
	}, 30)
	QueueActions.Parent = QueuePanel
	QueueActions.LayoutOrder = 4
	QueuePanel.LayoutOrder = 0

	Builders.BuildRow(Scope, Seam, Jian, {
		Builders.BuildButton(Scope, Seam, Jian, SyncConnectButtonText, AlwaysEnabled, UDim2.fromScale(1, 1), function()
			if SyncClient.IsConnected() then
				SyncSession.Disconnect()
				return
			end

			local Ok, Err = pcall(function()
				SyncSession.Connect()
			end)

			if not Ok then
				SyncStatusText.Value = `Connect failed: {Err}`
				SyncConnectButtonText.Value = "Connect to Sync"
				warn(Err)
			end
		end),
	}, 32).Parent = HomeList

	Builders.BuildRow(Scope, Seam, Jian, {
		Builders.BuildButton(Scope, Seam, Jian, "Open Editor", AlwaysEnabled, UDim2.fromScale(1, 1), function()
			SetView("editor")
		end),
	}, 32).Parent = HomeList

	local SyncSettingsChildren = {
		Scope:New(Jian.Text, {
			Text = "Settings apply to sync imports and are sent to Figma while paired.",
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 32),
			TextColor3 = Color3.fromRGB(170, 170, 170),
		}),
	}

	for _, row in BuildAutoImportSettingsRows(AlwaysEnabled) do
		table.insert(SyncSettingsChildren, row)
	end

	Builders.BuildSection(Scope, Seam, Jian, "Sync Settings", SyncSettingsChildren, HomeList, true)
end

local function BuildEditor(parent)
	local ScrollingList = Scope:New(Jian.ScrollingList, {
		Parent = parent,
	})

	Scope:New(Jian.Padding, {
		Parent = ScrollingList,
	})

	Builders.BuildRow(Scope, Seam, Jian, {
		Builders.BuildButton(Scope, Seam, Jian, "Back to Home", AlwaysEnabled, UDim2.fromScale(1, 1), function()
			SetView("home")
		end),
	}, 28).Parent = ScrollingList

	Scope:New(Jian.Text, {
		Parent = ScrollingList,
		Visible = ShowNoSelectionWarning,
		Active = IsDefaultElementEnabled,
		Text = "Select a UI object (ScreenGui or GuiObject) to start using the plugin.",
		TextColor3 = Color3.fromRGB(255, 170, 40),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 36),
	})

	Builders.BuildSection(Scope, Seam, Jian, "Figma Properties", {
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildTextInput(Scope, InputRefs, Jian, "XPosition", "X Position", IsAnyUIObjectElementEnabled),
			Builders.BuildTextInput(Scope, InputRefs, Jian, "YPosition", "Y Position", IsAnyUIObjectElementEnabled),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildTextInput(Scope, InputRefs, Jian, "Width", "Width", IsDefaultElementEnabled),
			Builders.BuildTextInput(Scope, InputRefs, Jian, "Height", "Height", IsDefaultElementEnabled),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildTextInput(Scope, InputRefs, Jian, "Name", "Name", IsDefaultElementEnabled),
			Builders.BuildTextInput(Scope, InputRefs, Jian, "ImageId", "Image Id", IsAnyUIObjectElementEnabled),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildTextInput(Scope, InputRefs, Jian, "AnchorPointX", "Anchor Point X", IsAnyUIObjectElementEnabled),
			Builders.BuildTextInput(Scope, InputRefs, Jian, "AnchorPointY", "Anchor Point Y", IsAnyUIObjectElementEnabled),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildTextInput(Scope, InputRefs, Jian, "Rotation", "Rotation", IsAnyUIObjectElementEnabled),
			Builders.BuildTextInput(Scope, InputRefs, Jian, "ShadowRadius", "Shadow Radius", IsAnyUIObjectElementEnabled),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildTextInput(Scope, InputRefs, Jian, "StrokeThickness", "Stroke Thickness", IsAnyUIObjectElementEnabled),
			Builders.BuildTextInput(Scope, InputRefs, Jian, "ShadowX", "Shadow X Offset", IsAnyUIObjectElementEnabled),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildTextInput(Scope, InputRefs, Jian, "ShadowY", "Shadow Y Offset", IsAnyUIObjectElementEnabled),
			Builders.BuildTextInput(Scope, InputRefs, Jian, "ShadowSpread", "Shadow Spread", IsAnyUIObjectElementEnabled),
		}),
	}, ScrollingList, true)

	Builders.BuildSection(Scope, Seam, Jian, "Settings", {
		Builders.BuildSettingOption(
			Scope,
			Seam,
			Jian,
			"Aspect Ratio Constraint",
			"Keep the Figma aspect ratio on the selected instance.",
			IsAnyUIObjectElementEnabled,
			SettingValues.KeepAspectRatio
		),
		Builders.BuildSettingOption(
			Scope,
			Seam,
			Jian,
			"Clip Descendants",
			"Clip children to the instance bounds.",
			IsAnyUIObjectElementEnabled,
			SettingValues.ClipDescendants
		),
		Builders.BuildSettingOption(
			Scope,
			Seam,
			Jian,
			"UI Shadows",
			"Prefer native UIShadow for drop shadows on this instance.",
			IsAnyUIObjectElementEnabled,
			SettingValues.UseUIShadows
		),
	}, ScrollingList, true)

	Builders.BuildSection(Scope, Seam, Jian, "Instance Building", {
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildButton(Scope, Seam, Jian, "New ImageLabel", IsDefaultElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(CreateInstanceCallbacks, "ImageLabel", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "New ImageButton", IsDefaultElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(CreateInstanceCallbacks, "ImageButton", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "New TextLabel", IsDefaultElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(CreateInstanceCallbacks, "TextLabel", CurrentSelectedInstance.Value)
			end),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildButton(Scope, Seam, Jian, "New TextButton", IsDefaultElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(CreateInstanceCallbacks, "TextButton", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "New TextBox", IsDefaultElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(CreateInstanceCallbacks, "TextBox", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "New Frame", IsDefaultElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(CreateInstanceCallbacks, "Frame", CurrentSelectedInstance.Value)
			end),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildButton(Scope, Seam, Jian, "New ScrollingFrame", IsDefaultElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(CreateInstanceCallbacks, "ScrollingFrame", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "New UICorner", IsDefaultElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(CreateInstanceCallbacks, "UICorner", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "New UIStroke", IsDefaultElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(CreateInstanceCallbacks, "UIStroke", CurrentSelectedInstance.Value)
			end),
		}),
	}, ScrollingList)

	Builders.BuildSection(Scope, Seam, Jian, "Convert Selected", {
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildButton(Scope, Seam, Jian, "To ImageLabel", IsAnyUIObjectElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(ConvertInstanceCallbacks, "ImageLabel", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "To ImageButton", IsAnyUIObjectElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(ConvertInstanceCallbacks, "ImageButton", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "To Frame", IsAnyUIObjectElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(ConvertInstanceCallbacks, "Frame", CurrentSelectedInstance.Value)
			end),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildButton(Scope, Seam, Jian, "To TextLabel", IsAnyUIObjectElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(ConvertInstanceCallbacks, "TextLabel", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "To TextButton", IsAnyUIObjectElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(ConvertInstanceCallbacks, "TextButton", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "To TextBox", IsAnyUIObjectElementEnabled, Builders.ThirdWidth, function()
				RunCallbacks(ConvertInstanceCallbacks, "TextBox", CurrentSelectedInstance.Value)
			end),
		}),
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildButton(Scope, Seam, Jian, "To ScrollingFrame", IsAnyUIObjectElementEnabled, Builders.HalfWidth, function()
				RunCallbacks(ConvertInstanceCallbacks, "ScrollingFrame", CurrentSelectedInstance.Value)
			end),
			Builders.BuildButton(Scope, Seam, Jian, "To CanvasGroup", IsAnyUIObjectElementEnabled, Builders.HalfWidth, function()
				RunCallbacks(ConvertInstanceCallbacks, "CanvasGroup", CurrentSelectedInstance.Value)
			end),
		}),
	}, ScrollingList)

	Builders.BuildSection(Scope, Seam, Jian, "Image Mapping", {
		Builders.BuildRow(Scope, Seam, Jian, {
			Builders.BuildButton(Scope, Seam, Jian, "Open Image Mapping", IsAnyUIObjectElementEnabled, UDim2.fromScale(1, 1), function()
				SetView("imageMapping")
			end),
		}),
	}, ScrollingList)

	InputRefs.ImportJSON = Scope:New("TextBox", {
		MultiLine = true,
		ClearTextOnFocus = false,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		PlaceholderText = "Paste export JSON here...",
		Size = UDim2.new(1, 0, 0, 100),
		Text = "",
		BackgroundColor3 = Color3.fromRGB(50, 50, 50),
		TextColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		Font = Enum.Font.BuilderSans,
		TextSize = 14,
		Active = IsAutoImportElementEnabled,
		Interactable = IsAutoImportElementEnabled,
		[Seam.Children] = {
			Scope:New("UIPadding", {
				PaddingTop = UDim.new(0, 4),
				PaddingBottom = UDim.new(0, 4),
				PaddingLeft = UDim.new(0, 6),
				PaddingRight = UDim.new(0, 6),
			}),
			Scope:New("UICorner", {CornerRadius = UDim.new(0, 6)}),
			Scope:New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Color3.fromRGB(40, 40, 40),
			}),
		},
	})

	local AutoImportChildren = {
		Scope:New(Jian.Text, {
			Visible = ShowAutoImportWarning,
			Active = IsAutoImportElementEnabled,
			Text = "Opportunistic import needs a ScreenGui or a GuiObject under one.",
			TextColor3 = Color3.fromRGB(255, 170, 40),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 24),
		}),
	}

	for _, row in BuildAutoImportSettingsRows(IsAutoImportElementEnabled) do
		table.insert(AutoImportChildren, row)
	end

	table.insert(AutoImportChildren, InputRefs.ImportJSON)
	table.insert(AutoImportChildren, Builders.BuildRow(Scope, Seam, Jian, {
		Builders.BuildButton(Scope, Seam, Jian, "Import Now", IsAutoImportElementEnabled, UDim2.fromScale(1, 1), function()
			local Ok, Err = pcall(function()
				RunWithLoading("Importing…", function()
					Data.ApplyImportSettingsToRoot(Seam, CurrentSelectedInstance.Value, SettingValues)
					RunCallbacks(AutoImportCallbacks, Builders.ReadText(InputRefs, "ImportJSON"), CurrentSelectedInstance.Value)
					InputRefs.ImportJSON.Text = ""
				end)
			end)

			if not Ok then
				warn(Err)
			end
		end),
	}))

	Builders.BuildSection(Scope, Seam, Jian, "Opportunistic Import", AutoImportChildren, ScrollingList)

	Scope:New(Jian.TextButton, {
		Parent = ScrollingList,
		Size = UDim2.new(1, 0, 0, 30),
		Text = "Apply Changes",
		Active = IsDefaultElementEnabled,
		[Seam.OnEvent "Activated"] = function()
			local Selected = CurrentSelectedInstance.Value

			if not Selected then
				return
			end

			local ApplyData = Data.CollectApplyData(Selected, function(key)
				return Builders.ReadText(InputRefs, key)
			end, SettingValues)
			RunCallbacks(ApplyCallbacks, ApplyData, Selected)
		end,
	})
end

local function BuildImageMapping(parent)
	local Root = Scope:New("Frame", {
		Parent = parent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	})

	local BackRow = Builders.BuildRow(Scope, Seam, Jian, {
		Builders.BuildButton(Scope, Seam, Jian, "Back to Editor", AlwaysEnabled, UDim2.fromScale(1, 1), function()
			SetView("editor")
		end),
	}, 28)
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

local function BuildInterface()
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
		Position = Scope:Computed(function(Use)
			return UDim2.fromScale(-Use(PageMotion), 0)
		end),
		Active = IsHomeVisible,
	})

	local EditorPage = Scope:New("Frame", {
		Parent = PageHost,
		Name = "EditorPage",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Position = Scope:Computed(function(Use)
			return UDim2.fromScale(1 - Use(PageMotion), 0)
		end),
		Active = IsEditorVisible,
	})

	local ImageMappingPage = Scope:New("Frame", {
		Parent = PageHost,
		Name = "ImageMappingPage",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Position = Scope:Computed(function(Use)
			return UDim2.fromScale(2 - Use(PageMotion), 0)
		end),
		Active = IsImageMappingVisible,
	})

	BuildHome(HomePage)
	BuildEditor(EditorPage)
	BuildImageMapping(ImageMappingPage)

	-- Centered host (no UIListLayout): layout containers pivot rotation at top-left.
	SpinnerHost = Scope:New("Frame", {
		Name = "SpinnerHost",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -24),
		Size = UDim2.fromOffset(48, 48),
		Rotation = 0,
		ZIndex = 101,
		[Seam.Children] = {
			Scope:New("ImageLabel", {
				Name = "Spinner",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 1),
				Image = LoadingSpinnerImage,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 102,
			}),
		},
	})

	Scope:New("Frame", {
		Parent = Widget,
		Name = "LoadingOverlay",
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 100,
		Visible = IsLoadingOverlayVisible,
		Active = IsLoadingOverlayVisible,
		[Seam.Children] = {
			SpinnerHost,
			Scope:New(Jian.Text, {
				Text = LoadingOverlayText,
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

local function RefreshQueueUi()
	local Pending = ImportQueue.GetPending()

	if not Pending then
		QueueVisible.Value = false
		QueueSummary.Value = ""
		QueueProgress.Value = 1
		return
	end

	local Summary = Pending.Payload._summary or {}
	QueueVisible.Value = true
	QueueSummary.Value = `{Summary.rootName or "Import"} · {Summary.nodeCount or 0} nodes · {Summary.imageCount or 0} images`
	QueueProgress.Value = ImportQueue.GetProgress()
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

	BuildInterface()
	BindSettingObservers()
	SyncSettingValuesToStore()
	SmokeOpen(Widget)

	SyncSession.OnStatusChanged(function(status)
		SyncStatusText.Value = status
		SyncConnectButtonText.Value = if SyncClient.IsConnected()
			then "Disconnect from Sync"
			else "Connect to Sync"

		if IsLoadingActive() then
			EnsureSpinnerLoop()
		end
	end)

	ImportQueue.OnChanged(function()
		RefreshQueueUi()
	end)

	EnsureSpinnerLoop()

	RunService.Heartbeat:Connect(function()
		local Pending = ImportQueue.GetPending()

		if not Pending then
			return
		end

		QueueProgress.Value = ImportQueue.GetProgress()

		-- Backup for plugin contexts where task.delay can miss the expire.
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
				CurrentSelectedInstance.Value = nil
				Data.ApplySelectionToInputs(nil, InputRefs, SettingValues)
				return
			end

			local SelectedObject = Selection[1]

			if SelectedObject:IsA("GuiObject") or SelectedObject:IsA("ScreenGui") then
				CurrentSelectedInstance.Value = SelectedObject
				Data.ApplySelectionToInputs(SelectedObject, InputRefs, SettingValues)
				return
			end

			CurrentSelectedInstance.Value = nil
			Data.ApplySelectionToInputs(nil, InputRefs, SettingValues)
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
	CurrentSelectedInstance.Value = selectedInstance
	Data.ApplySelectionToInputs(selectedInstance, InputRefs, SettingValues)
end

-- Silence unused Protocol lint when only Session uses types through Client.
local _ = Protocol.DefaultPort

return Interface
