// Request/response calls from the MCP server to the Figma or Studio plugin.
// The relay sends `agentCommand` with a requestId; the plugin answers with
// `agentResult` carrying the same requestId and `{ ok, result | error }`.

const ROLE_NAMES = {
	figma: "The Figma plugin",
	studio: "Roblox Studio",
};

export function createBridge(getLiveClient, send) {
	const pending = new Map();
	let nextRequestId = 0;

	function request(role, command, args, timeoutMs) {
		const socket = getLiveClient(role);

		if (!socket) {
			return Promise.reject(new Error(`${ROLE_NAMES[role]} is not connected to Sync Host.`));
		}

		nextRequestId += 1;
		const requestId = `agent_${nextRequestId}`;

		return new Promise((resolve, reject) => {
			const timer = setTimeout(() => {
				pending.delete(requestId);
				reject(new Error(`${ROLE_NAMES[role]} did not answer within ${timeoutMs / 1000}s.`));
			}, timeoutMs);

			pending.set(requestId, { role, resolve, reject, timer });
			send(socket, {
				type: "agentCommand",
				requestId,
				payload: { command, args: args || {} },
			});
		});
	}

	function handleResult(role, message) {
		const entry = pending.get(message.requestId);

		if (!entry || entry.role !== role) {
			return;
		}

		pending.delete(message.requestId);
		clearTimeout(entry.timer);

		const payload = message.payload || {};

		if (payload.ok) {
			entry.resolve(payload.result);
		} else {
			entry.reject(new Error(payload.error || "Unknown plugin error."));
		}
	}

	function rejectRole(role) {
		for (const [requestId, entry] of pending) {
			if (entry.role !== role) {
				continue;
			}

			pending.delete(requestId);
			clearTimeout(entry.timer);
			entry.reject(new Error(`${ROLE_NAMES[role]} disconnected before answering.`));
		}
	}

	return { request, handleResult, rejectRole };
}
