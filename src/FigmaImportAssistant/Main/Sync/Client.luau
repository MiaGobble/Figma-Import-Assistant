local Client = {}

const HttpService = game:GetService("HttpService")

local Protocol = require(script.Parent.Protocol)

export type MessageHandler = (message : {[string] : any}) -> ()

local ActiveClient : any? = nil
local Connections : {RBXScriptConnection} = {}
local Handlers : {MessageHandler} = {}
local Connected = false
local Paired = false
local IntentionalClose = false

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
	return Connected and ActiveClient ~= nil
end

function Client.IsPaired() : boolean
	return Paired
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
	IntentionalClose = true
	DisconnectAll()
	Paired = false
	Connected = false

	if ActiveClient then
		pcall(function()
			ActiveClient:Close()
		end)
	end

	ActiveClient = nil
end

function Client.Connect(url : string?)
	Client.Disconnect()
	IntentionalClose = false

	local TargetUrl = url or Protocol.DefaultUrl
	local Ok, StreamClientOrErr = pcall(function()
		return HttpService:CreateWebStreamClient(Enum.WebStreamClientType.WebSocket, {
			Url = TargetUrl,
		})
	end)

	if not Ok then
		error(`Failed to open sync WebSocket ({TargetUrl}): {StreamClientOrErr}. Is \`npm run relay\` running?`)
	end

	ActiveClient = StreamClientOrErr

	table.insert(Connections, ActiveClient.Opened:Connect(function(_statusCode, _headers)
		Connected = true
		Client.Send(Protocol.Types.Hello, {
			role = "studio",
		})
		FireHandlers({
			type = Protocol.Types.Hello,
			payload = { ok = true, role = "studio", localOpen = true },
		})
	end))

	table.insert(Connections, ActiveClient.MessageReceived:Connect(function(raw)
		local Message = Protocol.Decode(tostring(raw))

		if not Message then
			return
		end

		if Message.type == Protocol.Types.Paired then
			local Payload = Message.payload or {}
			Paired = Payload.paired == true
		end

		FireHandlers(Message)
	end))

	table.insert(Connections, ActiveClient.Closed:Connect(function()
		local WasIntentional = IntentionalClose
		Connected = false
		Paired = false
		ActiveClient = nil

		if WasIntentional then
			return
		end

		FireHandlers({
			type = "error",
			payload = {
				message = `Sync WebSocket closed. Is the relay running? (\`npm run relay\` → {TargetUrl})`,
			},
		})
	end))

	table.insert(Connections, ActiveClient.Error:Connect(function(statusCode, errorMessage)
		local Status = tonumber(statusCode)
		local Detail = if type(errorMessage) == "string" and errorMessage ~= "" then errorMessage else tostring(statusCode)

		FireHandlers({
			type = "error",
			payload = {
				message = `WebSocket error{if Status then ` ({Status})` else ""}: {Detail}. Is \`npm run relay\` running?`,
			},
		})
	end))
end

return Client
