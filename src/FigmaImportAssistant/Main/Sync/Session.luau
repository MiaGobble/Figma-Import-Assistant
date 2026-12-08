local Session = {}

const StarterGui = game:GetService("StarterGui")
const SelectionService = game:GetService("Selection")
const HttpService = game:GetService("HttpService")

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

local StatusHandlers : {(status : string) -> ()} = {}
local StatusText = "Disconnected"
local ExpireThread : thread? = nil
local FigmaWaitThread : thread? = nil

local function SetStatus(status : string)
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

local function CancelFigmaWaitThread()
	if FigmaWaitThread then
		task.cancel(FigmaWaitThread)
		FigmaWaitThread = nil
	end
end

local function BeginFigmaWaitTimeout()
	CancelFigmaWaitThread()
	FigmaWaitThread = task.delay(Protocol.FigmaWaitTimeoutSeconds, function()
		FigmaWaitThread = nil

		if StatusText ~= "Waiting for Figma…" then
			return
		end

		CancelExpireThread()
		ImportQueue.Clear()
		Client.Disconnect()
		SetStatus("Figma timed out")
	end)
end

local function CountNodes(nodes : {any}) : number
	local Count = 0

	local function Walk(list : {any})
		for _, node in list do
			if type(node) ~= "table" then
				continue
			end

			Count += 1

			if type(node.children) == "table" then
				Walk(node.children)
			end
		end
	end

	Walk(nodes)
	return Count
end

local function StampImageIds(nodes : {any}, imageMap : {[string] : any}?)
	if type(imageMap) ~= "table" then
		return
	end

	local function Walk(list : {any})
		for _, node in list do
			if type(node) ~= "table" then
				continue
			end

			local NodeId = tostring(node.id or "")

			if NodeId ~= "" and imageMap[NodeId] ~= nil then
				node.imageAssetId = imageMap[NodeId]
			end

			if type(node.children) == "table" then
				Walk(node.children)
			end
		end
	end

	Walk(nodes)
end

function Session.OnStatusChanged(handler : (status : string) -> ())
	table.insert(StatusHandlers, handler)
end

function Session.GetStatus() : string
	return StatusText
end

function Session.PushSettings()
	if not Client.IsConnected() or not Client.IsPaired() then
		return
	end

	Client.Send(Protocol.Types.Settings, SettingsStore.ToFigmaSnapshot())
end

function Session.Connect()
	local Ok, Err = pcall(function()
		Client.Connect(Protocol.DefaultUrl)
	end)

	if not Ok then
		SetStatus(`Connect failed: {Err}`)
		error(Err)
	end

	SetStatus("Connecting…")
end

function Session.Disconnect()
	CancelExpireThread()
	CancelFigmaWaitThread()
	ImportQueue.Clear()
	Client.Disconnect()
	SetStatus("Disconnected")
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

		local Ok, Err = pcall(function()
			Session.DeclinePending("expired")
		end)

		if not Ok then
			ImportQueue.Clear()
			SetStatus("Import expired")
			warn(`Sync import expire failed: {Err}`)
		end
	end)
end

Client.OnMessage(function(message)
	local MessageType = message.type
	local Payload = message.payload or {}
	local RequestId = message.requestId or HttpService:GenerateGUID(false)

	if MessageType == Protocol.Types.Hello then
		if Client.IsPaired() then
			CancelFigmaWaitThread()
			SetStatus("Synced")
			Session.PushSettings()
		else
			SetStatus("Waiting for Figma…")
			BeginFigmaWaitTimeout()
		end

		return
	end

	if MessageType == Protocol.Types.Paired then
		if Payload.paired == true then
			CancelFigmaWaitThread()
			SetStatus("Synced")
			Session.PushSettings()
		else
			SetStatus("Waiting for Figma…")
			BeginFigmaWaitTimeout()
		end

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

		-- Expected while Figma has not joined yet; keep waiting instead of sticking on Sync error.
		if string.find(ErrorMessage, "No figma client", 1, true) then
			if Client.IsConnected() and not Client.IsPaired() then
				SetStatus("Waiting for Figma…")
				BeginFigmaWaitTimeout()
			end

			return
		end

		SetStatus(`Sync error: {ErrorMessage}`)
	end
end)

return Session
