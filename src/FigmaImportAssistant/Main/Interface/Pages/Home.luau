local Home = {}

-- Imports
local Packages = script.Parent.Parent.Parent.Parent.Packages
local Seam = require(Packages.Seam)
local Jian = require(Packages.Jian)
local State = require(script.Parent.Parent.State)
local Builders = require(script.Parent.Parent.Modules.Builders)
local SettingCatalog = require(script.Parent.Parent.Modules.SettingCatalog)
local GuideLink = require(script.Parent.Parent.Components.GuideLink)
local SyncSession = require(script.Parent.Parent.Parent.Sync.Session)

function Home.Mount(parent : Instance)
	local Scope = State.Scope

	local HomeList = Scope:New(Jian.ScrollingList, {
		Parent = parent,
		Visible = Scope:Computed(function(use)
			return not use(State.IsSyncOff)
		end),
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
		Text = Scope:Computed(function(use)
			return `Sync: {use(State.SyncStatusText)}`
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
		Visible = State.QueueVisible,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromScale(1, 0),
		LayoutOrder = 0,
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
				Text = State.QueueSummary,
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
						Size = Scope:Computed(function(use)
							return UDim2.fromScale(use(State.QueueProgress), 1)
						end),
						[Seam.Children] = {
							Scope:New("UICorner", {CornerRadius = UDim.new(1, 0)}),
						},
					}),
				},
			}),
		},
	})

	local QueueActions = Builders.Row(Scope, {
		Height = 30,
		Children = {
			Builders.Button(Scope, {
				Text = "Accept",
				Active = State.IsAlwaysEnabled,
				Size = Builders.HalfWidth,
				OnActivated = function()
					local Ok, Err = pcall(function()
						State.RunWithLoading("Importing…", function()
							SyncSession.AcceptPending()
						end)
					end)

					if not Ok then
						warn(Err)
					end
				end,
			}),
			Builders.Button(Scope, {
				Text = "Decline",
				Active = State.IsAlwaysEnabled,
				Size = Builders.HalfWidth,
				OnActivated = function()
					SyncSession.DeclinePending("declined")
				end,
			}),
		},
	})
	QueueActions.Parent = QueuePanel
	QueueActions.LayoutOrder = 4

	Builders.FullWidthButton(Scope, "Open Editor", State.IsAlwaysEnabled, function()
		State.SetView("editor")
	end).Parent = HomeList

	local SyncSettingsChildren = {
		Scope:New(Jian.Text, {
			Text = "Settings apply to sync imports and are sent to Figma while paired.",
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 32),
			TextColor3 = Color3.fromRGB(170, 170, 170),
		}),
	}

	for _, row in Builders.SettingOptionRows(Scope, SettingCatalog.GetSyncOptions(), State.SettingValues, State.IsAlwaysEnabled) do
		table.insert(SyncSettingsChildren, row)
	end

	Builders.Section(Scope, {
		Text = "Sync Settings",
		Children = SyncSettingsChildren,
		Parent = HomeList,
		DefaultOpen = true,
	})

	Scope:New("Frame", {
		Parent = HomeList,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromScale(1, 0),
		[Seam.Children] = {
			Scope:New("UIPadding", {PaddingTop = UDim.new(0, 8)}),
			Scope:New("UIListLayout", {
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Scope:New(Jian.Text, {
				Text = "Need help? Copy the guide link:",
				Size = UDim2.new(1, 0, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.fromRGB(180, 180, 180),
				LayoutOrder = 1,
			}),
			GuideLink(Scope, 2),
		},
	})
end

return Home
