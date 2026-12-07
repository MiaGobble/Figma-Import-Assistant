# How to Import

Import sends your Figma selection to Studio through **Sync Host**, a small app you install on your computer (same idea as Rojo). Figma uploads PNGs with Open Cloud through Sync Host, then Studio confirms a one-shot import into a new `ScreenGui`.

You do **not** need a terminal. Install Sync Host, click **Enable Sync**, then use the Figma and Studio plugins.

Clipboard JSON, with no Sync Host and no Open Cloud key, lives in [Using the Editor](./using-the-editor.md).

In Figma, put the UI you care about inside a parent frame that matches your target viewport. A 1920x1080 frame is the usual 16:9 setup, and it matches the plugin's default parent size when no Figma size is stored yet.

::: warning
Exports that are not wrapped in a clear parent frame are harder to scale and position. Prefer a 1920x1080 (or other fixed) parent frame.
:::

## 1. Install Sync Host

Download the installer for your OS from the [Sync Host releases](https://github.com/MiaGobble/Figma-Import-Assistant/releases) page:

| OS | Installer |
| --- | --- |
| Windows | `FigmaImportAssistant-SyncHost-Setup-….exe` (double-click, finish the wizard) |
| macOS | `FigmaImportAssistant-SyncHost-…-mac.dmg` (open, drag to Applications) |
| Linux | `.AppImage` (mark executable and run) or `.deb` (install with your package manager) |

Then:

1. Open **Figma Import Assistant Sync Host** from your Start menu / Applications / app launcher
2. Click **Enable Sync**
3. Leave **Enable on startup** and **Allow in background** on unless you prefer otherwise

Default URL: `ws://localhost:3847`. With **Allow in background**, closing the window keeps Sync running in the tray.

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

Studio pushes auto-import settings to Figma while paired (Infer Frames, Infer Text, and the rest), including **Auto-approve sync requests**. What those checkboxes do is on [Auto Importing](./auto-importing.md).

## 4. Export and send

1. Select the frame or subtree in Figma
2. Click **Export / Send to Studio**
3. Watch the upload progress bar (cancellable)
4. Studio shows a queued import with a **15 second** timer:
   - **Accept** creates a new `ScreenGui` under `StarterGui` with layout + `rbxassetid` images
   - **Decline** or timeout does nothing

While Studio is waiting, Figma greys out with **Awaiting confirmation in Studio**.

## Notes

- Studio WebSockets are edit-mode only (`HttpService:CreateWebStreamClient`)
- Figma cannot call `apis.roblox.com` directly. Sync Host performs the Open Cloud Image upload for Figma.
- Unchanged PNGs are skipped on later imports: Figma caches content hash → `assetId` in `clientStorage` and reuses it.
- Upload asset type is Open Cloud **Image** (usable as `rbxassetid://…` on `ImageLabel` / `ImageButton`)
- Nodes rasterized = every node that resolves to `ImageLabel` / `ImageButton` under the same class rules as Studio (tags + Infer Frames / Infer Text)

### Developers only

From a clone of the repo: `npm run sync-host:install`, then `npm run sync-host`. To build installers locally: `npm run sync-host:dist`.
