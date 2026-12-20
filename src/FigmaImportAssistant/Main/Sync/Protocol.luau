local Protocol = {}

-- Constants
Protocol.DefaultUrl = "ws://localhost:3847"
Protocol.DefaultPort = 3847
Protocol.QueueTimeoutSeconds = 15
Protocol.ReconnectSeconds = 3
Protocol.Types = {
	Hello = "hello",
	Paired = "paired",
	RoleTaken = "roleTaken",
	Closed = "closed",
	Settings = "settings",
	ImportRequest = "importRequest",
	ImportAccepted = "importAccepted",
	ImportDeclined = "importDeclined",
	ImportExpired = "importExpired",
	AwaitingConfirmation = "awaitingConfirmation",
	CancelUpload = "cancelUpload",
	AgentCommand = "agentCommand",
	AgentResult = "agentResult",
	Error = "error",
	Ping = "ping",
	Pong = "pong",
}

-- Services
const HttpService = game:GetService("HttpService")

function Protocol.Encode(messageType : string, payload : {[string] : any}?, requestId : string?) : string
	return HttpService:JSONEncode({
		type = messageType,
		requestId = requestId,
		payload = payload or {},
	})
end

function Protocol.Decode(raw : string) : {[string] : any}?
	local Ok, Decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)

	if not Ok or type(Decoded) ~= "table" then
		return nil
	end

	return Decoded
end

return Protocol
