local Session = {}

-- Constants
const SYNC_OFF_STATUS = "Off. Enable Sync in Sync Host."
const ROLE_TAKEN_STATUS = "In use by another Studio window"
const WAITING_FOR_FIGMA_STATUS = "Waiting for Figma…"
const USER_ONLY_SETTING = "AutoApproveSyncRequests"

-- Services
const StarterGui = game:GetService("StarterGui")
const SelectionService = game:GetService("Selection")
const HttpService = game:GetService("HttpService")

-- Imports
local Packages = script.Parent.Parent.Parent.Packages
local Seam = require(Packages.Seam)
local Client = require(script.Parent.Client)
local Protocol = require(script.Parent.Protocol)
local SettingsStore = require(script.Parent.SettingsStore)
local ImportQueue = require(script.Parent.ImportQueue)
local AppImportInterpreter = require(script.Parent.Parent.CorrectionHandler.AppImportInterpreter)
local Creator = require(script.Parent.Parent.CorrectionHandler.Creator)
local Utility = require(script.Parent.Parent.Utility)
local Pure = require(script.Parent.Parent.Pure)
local SettingCatalog = require(script.Parent.Parent.Interface.Modules.SettingCatalog)

-- Variables
local StatusHandlers : {(status : string) -> ()} = {}
local SettingsHandlers : {(settings : {[string] : boolean}) -> ()} = {}
local StatusText = "Connecting…"
local ExpireThread : thread? = nil
local ReconnectThread : thread? = nil
local WasRoleTaken = false

local function SetStatus(status : string)
	if status == StatusText then
		return
	end

	StatusText = status

	for _, handler in StatusHandlers do
		task.spawn(handler, status)
	end
end

local function CancelExpireThread()
	if ExpireThread then
		task.cancel(ExpireThread)
		ExpireThread = nil
	end
end

local function KeepConnected()
	while true do
		if not Client.IsActive() and not pcall(Client.Connect, Protocol.DefaultUrl) then
			SetStatus(SYNC_OFF_STATUS)
		end

		task.wait(Protocol.ReconnectSeconds)
	end
end

local function DescribeSettings() : {{[string] : any}}
	local Settings = {}

	for _, option in SettingCatalog.GetSyncOptions() do
		table.insert(Settings, {
			key = option.Key,
			title = option.Title,
			description = option.Description,
			value = SettingsStore.Get(option.Key),
		})
	end

	return Settings
end

local function ApplyAgentSettings(settings : {[string] : any}) : {{[string] : any}}
	local Defaults = SettingsStore.GetDefaults()

	if settings[USER_ONLY_SETTING] ~= nil then
		error("Only the user can change auto-approve, in the Studio plugin.", 0)
	end

	for key, value in settings do
		if Defaults[key] == nil or type(value) ~= "boolean" then
			error(`Unknown setting "{key}". Call get_import_settings for valid keys.`, 0)
		end
	end

	SettingsStore.SetMany(settings)

	for _, handler in SettingsHandlers do
		task.spawn(handler, settings)
	end

	return DescribeSettings()
end

local function RunAgentCommand(command : string, args : {[string] : any}) : any
	if command == "getSettings" then
		return DescribeSettings()
	end

	if command == "setSettings" then
		return ApplyAgentSettings(args.settings or {})
	end

	error(`Unknown command "{command}".`, 0)
end

local function HandleAgentCommand(requestId : string, payload : {[string] : any})
	local Ok, Result = pcall(RunAgentCommand, tostring(payload.command), payload.args or {})

	Client.Send(
		Protocol.Types.AgentResult,
		if Ok then {ok = true, result = Result} else {ok = false, error = tostring(Result)},
		requestId
	)
end

local function HandleClosed()
	CancelExpireThread()
	ImportQueue.Clear()
	SetStatus(if WasRoleTaken then ROLE_TAKEN_STATUS else SYNC_OFF_STATUS)
	WasRoleTaken = false
end

local function WalkNodes(nodes : {any}, visitor : (node : {[string] : any}) -> ())
	for _, node in nodes do
		if type(node) ~= "table" then
			continue
		end

		visitor(node)

		if type(node.children) == "table" then
			WalkNodes(node.children, visitor)
		end
	end
end

local function CountNodes(nodes : {any}) : number
	local Count = 0

	WalkNodes(nodes, function()
		Count += 1
	end)

	return Count
end

local function StampImageIds(nodes : {any}, imageMap : {[string] : any}?)
	if type(imageMap) ~= "table" then
		return
	end

	WalkNodes(nodes, function(node)
		local NodeId = tostring(node.id or "")

		if NodeId ~= "" and imageMap[NodeId] ~= nil then
			node.imageAssetId = imageMap[NodeId]
		end
	end)
end

local function HandlePairing(isPaired : boolean)
	if isPaired then
		SetStatus("Synced")
		Session.PushSettings()
		return
	end

	SetStatus(WAITING_FOR_FIGMA_STATUS)
end

function Session.OnStatusChanged(handler : (status : string) -> ())
	table.insert(StatusHandlers, handler)
end

-- Fires when an AI agent changes import settings through Sync Host.
function Session.OnSettingsChanged(handler : (settings : {[string] : boolean}) -> ())
	table.insert(SettingsHandlers, handler)
end

function Session.GetStatus() : string
	return StatusText
end

function Session.IsOff() : boolean
	return StatusText == SYNC_OFF_STATUS
end

function Session.IsConnected() : boolean
	return Client.IsConnected()
end

function Session.IsPaired() : boolean
	return Client.IsPaired()
end

function Session.PushSettings()
	if not Client.IsConnected() or not Client.IsPaired() then
		return
	end

	Client.Send(Protocol.Types.Settings, SettingsStore.ToFigmaSnapshot())
end

function Session.Start()
	ReconnectThread = task.spawn(KeepConnected)
end

function Session.Stop()
	if ReconnectThread then
		task.cancel(ReconnectThread)
		ReconnectThread = nil
	end

	CancelExpireThread()
	ImportQueue.Clear()
	Client.Disconnect()
end

function Session.AcceptPending() : boolean
	local Pending = ImportQueue.GetPending()

	if not Pending then
		return false
	end

	CancelExpireThread()
	local RequestId = Pending.RequestId
	local Payload = Pending.Payload
	ImportQueue.Clear()

	local Ok, Err = pcall(function()
		Session.PerformImport(Payload)
	end)

	if not Ok then
		Client.Send(Protocol.Types.ImportDeclined, {
			reason = "import_failed",
			error = tostring(Err),
		}, RequestId)
		SetStatus(`Import failed: {Err}`)
		error(Err)
	end

	Client.Send(Protocol.Types.ImportAccepted, {}, RequestId)
	SetStatus("Import accepted")
	return true
end

function Session.DeclinePending(reason : string?)
	local Pending = ImportQueue.GetPending()

	if not Pending then
		return
	end

	CancelExpireThread()
	local RequestId = Pending.RequestId
	ImportQueue.Clear()

	local MessageType = if reason == "expired" then Protocol.Types.ImportExpired else Protocol.Types.ImportDeclined
	Client.Send(MessageType, {
		reason = reason or "declined",
	}, RequestId)
	SetStatus(if reason == "expired" then "Import expired" else "Import declined")
end

function Session.PerformImport(payload : {[string] : any})
	local Nodes = payload.nodes or payload.Nodes

	if type(Nodes) ~= "table" then
		error("Sync import payload missing nodes")
	end

	StampImageIds(Nodes, payload.imageMap)

	local Envelope = {
		meta = payload.meta or {
			plugin = "roblox-figma-importer-assistant",
			schemaVersion = 3,
		},
		nodes = Nodes,
	}

	local Interpreted = AppImportInterpreter.InterpretJSONData(HttpService:JSONEncode(Envelope))
	local RootSize = payload.rootSize or {}
	local Width = tonumber(RootSize.width)
	local Height = tonumber(RootSize.height)

	if not Width or Width <= 0 or not Height or Height <= 0 then
		error("Sync import requires rootSize from the Figma parent frame")
	end

	local RootName = tostring((Nodes[1] and Nodes[1].name) or "FigmaImport")
	local Actions, BaseName = Pure.GetActionsFromName(RootName)

	if Actions.Continue then
		BaseName = "FigmaImport"
	end

	Utility.CreateUndoMarkerStart()

	local ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = if BaseName ~= "" then BaseName else "FigmaImport"
	ScreenGui.ResetOnSpawn = false
	ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ScreenGui.Parent = StarterGui

	Seam.New(ScreenGui, {
		[Seam.Attribute("FigmaSize")] = Vector2.new(Width, Height),
		[Seam.Attribute("FigmaPosition")] = Vector2.new(0, 0),
	})
	SettingsStore.ApplyToScreenGui(Seam, ScreenGui)

	Creator.CreateFromData(ScreenGui, Interpreted)
	Utility.CreateUndoMarkerEnd()
	SelectionService:Set({ScreenGui})
end

local function BeginQueue(requestId : string, payload : {[string] : any})
	local Ok, Err = ImportQueue.Push(requestId, payload)

	if not Ok then
		Client.Send(Protocol.Types.ImportDeclined, {
			reason = "busy",
			error = Err,
		}, requestId)
		return
	end

	Client.Send(Protocol.Types.AwaitingConfirmation, {
		timeoutSeconds = Protocol.QueueTimeoutSeconds,
	}, requestId)

	if ImportQueue.ShouldAutoApprove() then
		Session.AcceptPending()
		return
	end

	SetStatus("Awaiting confirmation")
	CancelExpireThread()
	ExpireThread = task.delay(Protocol.QueueTimeoutSeconds, function()
		ExpireThread = nil
		local Pending = ImportQueue.GetPending()

		if not Pending or Pending.RequestId ~= requestId then
			return
		end

		local DeclineOk, DeclineErr = pcall(function()
			Session.DeclinePending("expired")
		end)

		if not DeclineOk then
			ImportQueue.Clear()
			SetStatus("Import expired")
			warn(`Sync import expire failed: {DeclineErr}`)
		end
	end)
end

Client.OnMessage(function(message)
	local MessageType = message.type
	local Payload = message.payload or {}
	local RequestId = message.requestId or HttpService:GenerateGUID(false)

	if MessageType == Protocol.Types.Hello then
		HandlePairing(Client.IsPaired())
		return
	end

	if MessageType == Protocol.Types.Paired then
		HandlePairing(Payload.paired == true)
		return
	end

	if MessageType == Protocol.Types.AgentCommand then
		HandleAgentCommand(RequestId, Payload)
		return
	end

	if MessageType == Protocol.Types.RoleTaken then
		WasRoleTaken = true
		return
	end

	if MessageType == Protocol.Types.Closed then
		HandleClosed()
		return
	end

	if MessageType == Protocol.Types.ImportRequest then
		if not Client.IsPaired() then
			Client.Send(Protocol.Types.ImportDeclined, {
				reason = "not_paired",
				error = "Studio is not synced with Figma.",
			}, RequestId)
			return
		end

		local NodeCount = CountNodes(Payload.nodes or {})
		Payload._summary = {
			nodeCount = NodeCount,
			imageCount = Pure.GetDictionaryLength(Payload.imageMap or {}),
			rootName = tostring((Payload.nodes and Payload.nodes[1] and Payload.nodes[1].name) or "Import"),
		}
		BeginQueue(RequestId, Payload)
		return
	end

	if MessageType == Protocol.Types.Error then
		local ErrorMessage = tostring(Payload.message or "unknown")

		if ErrorMessage:find("No figma client", 1, true) then
			SetStatus(WAITING_FOR_FIGMA_STATUS)
			return
		end

		SetStatus(`Sync error: {ErrorMessage}`)
	end
end)

return Session
