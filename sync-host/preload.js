const { contextBridge, ipcRenderer } = require("electron");

contextBridge.exposeInMainWorld("syncHost", {
	getStatus: () => ipcRenderer.invoke("get-status"),
	enableSync: () => ipcRenderer.invoke("enable-sync"),
	disconnectSync: () => ipcRenderer.invoke("disconnect-sync"),
	setPrefs: (prefs) => ipcRenderer.invoke("set-prefs", prefs),
	onStatus: (handler) => {
		const listener = (_event, payload) => handler(payload);
		ipcRenderer.on("sync-status", listener);
		return () => ipcRenderer.removeListener("sync-status", listener);
	},
});
