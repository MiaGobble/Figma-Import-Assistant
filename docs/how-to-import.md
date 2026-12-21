# How to Import

The current best way to import UI from Figma into Studio is by using Sync Mode, which handles all of the dirty work for you.

To start, put the UI you made in Figma in a parent frame that matches your target viewport resolution. 1920×1080 is the usual 16:9 size and matches the plugin default when no Figma size is stored yet.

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
2. Sync turns on by itself. If the button says **Enable Sync**, click it
3. Leave **Enable on startup** and **Allow in background** on unless you prefer otherwise

Sync Host is the only place you turn Sync on or off. Both plugins connect to it on their own.

::: warning
Uh oh, Windows users might see a scary screen from Windows SmartScreen! Don't click "Don't Run"; this only appears because the application is unsigned. I'll work on getting this fixed.

In the meantime, press **More info** → **Run anyway**.
:::

## 2. Open Cloud key (Figma)

The Figma plugin asks for a key the first time you export. You can also set it up ahead of time with **Edit Open Cloud key**.

1. Open [Creator Dashboard credentials](https://create.roblox.com/dashboard/credentials)
2. Create an API key
3. Access Permissions → **Assets** → **Write** (`asset:write`)
4. Paste the key and your numeric Roblox **user id**
5. Click **Save**.

::: tip
Your API keys are saved locally to your machine for your privacy and security. However, this means you will need to re-enter it for every device you use!
:::

## 3. Pair Studio

There's nothing to click. With Sync Host on, open Studio (edit mode) and the Figma plugin, and they pair automatically. The blank card on the Studio home page tells you where things stand: a yellow dot means it's waiting for you to open the Figma plugin, and a green dot means you are ready.

Only one Studio window can use Sync at a time. The first one to connect keeps it, and the others show **In use by another Studio window** until it closes.

While paired, Studio pushes [Import Settings](./import-settings.md) to Figma. You can edit those toggles on the Studio home page under **Sync Settings**.

Want to auto-accept sync requests? Enable **Auto-approve sync requests** in sync settings in Studio.

## 4. Export and send

Now that everything is hooked up, you can prep and export your UI:
1. Apply [tags](./tags.md) when you need a specific class or to skip / group nodes
2. Select the frame or subtree in Figma
3. Click **Export / Send to Studio**
4. Without auto-approve, Studio queues the import for **15 seconds**:
   - **Accept** creates a new `ScreenGui` under `StarterGui` with layout and `rbxassetid` images
   - **Decline** or timeout does nothing

Sync mode will automatically apply image IDs when importing.

Want an AI agent to tag and import for you? See [Using with AI](./using-with-ai.md).
