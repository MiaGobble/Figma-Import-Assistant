---
sidebar_position: 4
---

# Sync mode

Sync connects the Figma plugin to the Roblox Studio plugin over a **localhost WebSocket relay** (same idea as Rojo). Figma uploads PNGs with Open Cloud, then Studio confirms a one-shot import into a new `ScreenGui`.

## 1. Start the relay

From the repo root:

```bash
npm run relay:install
npm run relay
```

Default URL: `ws://localhost:3847` (override with `FIGMA_SYNC_PORT` or `node relay/src/server.js <port>`). Figma's manifest only allows `localhost`, not `127.0.0.1`.

Leave this process running while you sync.

## 2. Open Cloud key (Figma, once)

In the Figma plugin, click **Start Sync**. If no key is saved, you get a setup page.

1. Open [Creator Dashboard credentials](https://create.roblox.com/dashboard/credentials)
2. Create an API key
3. Access Permissions → **Assets** → **Write** (`asset:write`)
4. Paste the key and your numeric Roblox **user id**
5. Save (stored in Figma `clientStorage` on this machine only)

## 3. Pair Studio

1. Open the Studio plugin home view
2. Click **Connect to Sync**
3. When both sides show synced/paired, you are ready

Studio pushes auto-import settings to Figma while paired (Infer Frames, Infer Text, etc.), including **Auto-approve sync requests**.

## 4. Export / send

1. Select the frame or subtree in Figma
2. In sync mode, click **Export / Send to Studio**
3. Watch the upload progress bar (cancellable)
4. Studio shows a queued import with a **15 second** timer:
   - **Accept** creates a new `ScreenGui` under `StarterGui` with layout + `rbxassetid` images
   - **Decline** or timeout does nothing

While Studio is waiting, Figma greys out with **Awaiting confirmation in Studio**.

## Opportunistic view

**Open Opportunistic View** keeps the old clipboard JSON + tag tools flow. It does not require the relay or Open Cloud.

## Notes

- Studio WebSockets are edit-mode only (`HttpService:CreateWebStreamClient`)
- Figma cannot call `apis.roblox.com` directly. The relay also exposes `POST /upload-image` and performs the Open Cloud Image upload for Figma.
- Unchanged PNGs are skipped on later syncs: Figma caches content hash → `assetId` in `clientStorage` and reuses it.
- Upload asset type is Open Cloud **Image** (usable as `rbxassetid://…` on `ImageLabel` / `ImageButton`)
- Nodes rasterized = every node that resolves to `ImageLabel` / `ImageButton` under the same class rules as Studio (tags + Infer Frames / Infer Text)
