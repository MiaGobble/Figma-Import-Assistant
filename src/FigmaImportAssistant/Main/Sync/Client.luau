local Client = {}

-- Services
const HttpService = game:GetService("HttpService")

-- Imports
local Protocol = require(script.Parent.Protocol)

-- Types extended
export type MessageHandler = (message : {[string] : any}) -> ()

-- Variables
local ActiveClient : any? = nil
local Connections : {RBXScriptConnection} = {}
local Handlers : {MessageHandler} = {}
local IsConnected = false
local IsPaired = false
local IsIntentionalClose = false

local function DisconnectAll()
	for _, connection in Connections do
		connection:Disconnect()
	end

	table.clear(Connections)
end

local function FireHandlers(message : {[string] : any})
	for _, handler in Handlers do
		task.spawn(handler, message)
	end
end

function Client.IsConnected() : boolean
	return IsConnected and ActiveClient ~= nil
end

function Client.IsActive() : boolean
	return ActiveClient ~= nil
end

function Client.IsPaired() : boolean
	return IsPaired
end

function Client.OnMessage(handler : MessageHandler)
	table.insert(Handlers, handler)
end

function Client.Send(messageType : string, payload : {[string] : any}?, requestId : string?)
	if not ActiveClient then
		return
	end

	local Ok, Err = pcall(function()
		ActiveClient:Send(Protocol.Encode(messageType, payload, requestId))
	end)

	if not Ok then
		warn(`Sync Client send failed: {Err}`)
	end
end

function Client.Disconnect()
	IsIntentionalClose = true
	DisconnectAll()
	IsPaired = false
	IsConnected = false

	if ActiveClient then
		pcall(function()
			ActiveClient:Close()
		end)
	end

	ActiveClient = nil
end

function Client.Connect(url : string?)
	Client.Disconnect()
	IsIntentionalClose = false

	local TargetUrl = url or Protocol.DefaultUrl
	local Ok, StreamClientOrErr = pcall(function()
		return HttpService:CreateWebStreamClient(Enum.WebStreamClientType.WebSocket, {
			Url = TargetUrl,
		})
	end)

	if not Ok then
		error(`Failed to open sync WebSocket ({TargetUrl}): {StreamClientOrErr}. Is Sync Host running with Sync enabled?`)
	end

	ActiveClient = StreamClientOrErr

	table.insert(Connections, ActiveClient.Opened:Connect(function()
		IsConnected = true
		Client.Send(Protocol.Types.Hello, {
			role = "studio",
		})
	end))

	table.insert(Connections, ActiveClient.MessageReceived:Connect(function(raw)
		local Message = Protocol.Decode(tostring(raw))

		if not Message then
			return
		end

		if Message.type == Protocol.Types.Paired then
			local Payload = Message.payload or {}
			IsPaired = Payload.paired == true
		end

		FireHandlers(Message)
	end))

	table.insert(Connections, ActiveClient.Closed:Connect(function()
		local WasIntentional = IsIntentionalClose
		DisconnectAll()
		IsConnected = false
		IsPaired = false
		ActiveClient = nil

		if WasIntentional then
			return
		end

		FireHandlers({type = Protocol.Types.Closed})
	end))

	table.insert(Connections, ActiveClient.Error:Connect(function()
		Client.Disconnect()
		FireHandlers({type = Protocol.Types.Closed})
	end))
end

return Client
