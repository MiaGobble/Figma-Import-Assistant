# How to Import

Sync sends a Figma selection to Studio through Sync Host: layout over a local WebSocket, PNGs through Open Cloud, then a one-shot import into a new `ScreenGui` under `StarterGui`.

Put the UI in a parent frame that matches your target viewport. 1920×1080 is the usual 16:9 size and matches the plugin default when no Figma size is stored yet.

::: warning
Exports without a clear parent frame are harder to scale and position. Prefer a fixed parent (for example 1920×1080). Sync also needs that parent size as `rootSize`; without it, the Studio import fails.
:::

Clipboard JSON is [Clipboard Import](./clipboard-import.md). Studio’s paste UI is under [Using the Editor](./using-the-editor.md).

## 1. Enable Sync Host

Download from [GitHub Releases](https://github.com/MiaGobble/Figma-Import-Assistant/releases):

| OS | Installer |
| --- | --- |
| Windows | `FigmaImportAssistant-SyncHost-Setup-….exe` |
| macOS | `FigmaImportAssistant-SyncHost-…-mac.dmg` |
| Linux | `.AppImage` or `.deb` |

1. Open **Figma Importer Assistant Sync Host**
2. Click **Enable Sync**
3. Leave **Enable on startup** and **Allow in background** on unless you prefer otherwise

Port is `3847` (`ws://localhost:3847`). With background allowed, closing the window keeps Sync in the tray. While running, the primary button reads **Disconnect**.

::: tip
Windows SmartScreen: **More info** → **Run anyway** for Releases builds from this repo.
:::

## 2. Open Cloud key (Figma, once)

In the Figma plugin, click **Start Sync**. If no key is saved, **Open Cloud setup** appears.

1. Open [Creator Dashboard credentials](https://create.roblox.com/dashboard/credentials)
2. Create an API key
3. Access Permissions → **Assets** → **Write** (`asset:write`)
4. Paste the key and your numeric Roblox **user id**
5. Save (**Save & continue**). Credentials stay in Figma `clientStorage` on this machine

Figma connects to Sync Host and waits for Studio.

## 3. Pair Studio

1. Open the Studio plugin (edit mode)
2. Click **Connect to Sync**
3. When Sync Host shows Figma and Studio online, and both plugins report paired, you are ready

While paired, Studio pushes [Import Settings](./import-settings.md) to Figma. Edit those toggles on the Studio home page under **Sync Settings** (same list also appears under Opportunistic Import in the editor). **Auto-approve sync requests** skips the 15s Accept queue.

Connected Studio label: **Disconnect from Sync**.

## 4. Export and send

1. Apply [tags](./tags.md) when you need a specific class or to skip / group nodes
2. Select the frame or subtree in Figma
3. Click **Export / Send to Studio**
4. Watch upload progress (**Cancel upload** if needed)
5. Without auto-approve, Studio queues the import for **15 seconds**:
   - **Accept** creates a new `ScreenGui` under `StarterGui` with layout and `rbxassetid` images
   - **Decline** or timeout does nothing

While Studio waits, Figma shows **Awaiting confirmation in Studio**.

Sync fills image ids during upload. [Image Mapping](./image-mapping.md) is for clipboard imports or later edits.

## Notes

- Sync WebSockets are edit-mode only. Stop playtesting first.
- Studio only stays connected when Figma is paired. After Connect, it waits up to 3 seconds for Figma (loading overlay). If Figma never pairs, status becomes **Figma timed out** and Studio disconnects. Start Sync in Figma first, then Connect in Studio.
- Sync Host uploads Open Cloud **Image** assets for Figma (`rbxassetid://…` on `ImageLabel` / `ImageButton`).
- Unchanged PNGs reuse a content-hash → `assetId` cache in Figma `clientStorage`.
- Rasterized nodes follow the same class rules as Studio (tags + Infer Frames / Infer Text).

### Developers

`npm run sync-host:install`, then `npm run sync-host`. Build installers with `npm run sync-host:dist`.
