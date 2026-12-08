-- Shared sync protocol constants (Studio side).
local Protocol = {}

Protocol.DefaultUrl = "ws://localhost:3847"
Protocol.DefaultPort = 3847
Protocol.QueueTimeoutSeconds = 15
Protocol.FigmaWaitTimeoutSeconds = 3

Protocol.Types = {
	Hello = "hello",
	Paired = "paired",
	Settings = "settings",
	ImportRequest = "importRequest",
	ImportAccepted = "importAccepted",
	ImportDeclined = "importDeclined",
	ImportExpired = "importExpired",
	AwaitingConfirmation = "awaitingConfirmation",
	CancelUpload = "cancelUpload",
	Error = "error",
	Ping = "ping",
	Pong = "pong",
}

function Protocol.Encode(messageType : string, payload : {[string] : any}?, requestId : string?) : string
	return game:GetService("HttpService"):JSONEncode({
		type = messageType,
		requestId = requestId,
		payload = payload or {},
	})
end

function Protocol.Decode(raw : string) : {[string] : any}?
	local Ok, Decoded = pcall(function()
		return game:GetService("HttpService"):JSONDecode(raw)
	end)

	if not Ok or type(Decoded) ~= "table" then
		return nil
	end

	return Decoded
end

return Protocol
