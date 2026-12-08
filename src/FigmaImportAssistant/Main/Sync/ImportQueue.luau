local ImportQueue = {}

-- Imports
local Protocol = require(script.Parent.Protocol)
local SettingsStore = require(script.Parent.SettingsStore)

-- Types extended
export type PendingRequest = {
	RequestId : string,
	Payload : {[string] : any},
	ReceivedAt : number,
	ExpiresAt : number,
}

-- Variables
local Pending : PendingRequest? = nil
local ChangedHandlers : {() -> ()} = {}

local function FireChanged()
	for _, handler in ChangedHandlers do
		task.spawn(handler)
	end
end

function ImportQueue.OnChanged(handler : () -> ())
	table.insert(ChangedHandlers, handler)
end

function ImportQueue.GetPending() : PendingRequest?
	return Pending
end

function ImportQueue.Clear()
	Pending = nil
	FireChanged()
end

function ImportQueue.GetRemainingSeconds() : number
	if not Pending then
		return 0
	end

	return math.max(0, Pending.ExpiresAt - os.clock())
end

function ImportQueue.GetProgress() : number
	if not Pending then
		return 0
	end

	local Total = Protocol.QueueTimeoutSeconds
	local Remaining = ImportQueue.GetRemainingSeconds()

	return math.clamp(Remaining / Total, 0, 1)
end

function ImportQueue.Push(requestId : string, payload : {[string] : any}) : (boolean, string?)
	if Pending then
		return false, "A sync import is already waiting for confirmation."
	end

	Pending = {
		RequestId = requestId,
		Payload = payload,
		ReceivedAt = os.clock(),
		ExpiresAt = os.clock() + Protocol.QueueTimeoutSeconds,
	}
	FireChanged()

	return true, nil
end

function ImportQueue.ShouldAutoApprove() : boolean
	return SettingsStore.Get("AutoApproveSyncRequests")
end

return ImportQueue
