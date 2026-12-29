<p align="center">
  <img src="native/Assets/thisplay-Rainbow.png" width="310" alt="thisplay">
</p>

# thisplay · ChatGPT and Codex for the MacBook Pro Touch Bar

See how much of your Codex quota you've used, check the context window, and adjust brightness or volume without leaving your editor. A running cat speeds up as CPU usage rises.

**thisplay reads local Codex sessions every 30 seconds.** ChatGPT conversation history is a separate, optional import. The app cannot show a live ChatGPT web message limit.

<p align="center">
  <img src="docs/images/styles.png" width="724" alt="Five Touch Bar styles shown with example values of 32% for five hours, 46% for seven days and approximately 72% for context">
</p>

*Style preview with sample data. The installed app also includes logo and cat selectors.*

## Build and open the app

You'll need a MacBook Pro with a Touch Bar, macOS 14 or later, Xcode Command Line Tools, and a standalone Node.js distribution with npm. The build was tested on Apple silicon with Node 20.19.5 installed through nvm. The build script expects Node's license alongside the distribution and checks for external dynamic libraries.

```sh
git clone https://github.com/korrio/thisplay.git
cd thisplay
npm run build:mac
open "$HOME/Applications/thisplay.app"
```

The native build uses Swift, AppKit and Node's built-in modules. It bundles Node inside the app, so you can open **thisplay** from Finder afterward. No npm dependencies or MTMR installation are required for this build. The resulting app is signed locally and has not been notarized.

Run a Codex session on this Mac to populate the meters. The first scan may take longer than subsequent updates.

## Using thisplay

- Tap the usage area or click the menu bar icon to open settings. Choose **Text**, **Continuous**, **Segmented**, **Rainbow** or **Aurora**. Aurora animates the color inside the measured portion of each bar.
- Choose a wordmark under **Logo** and a running animation under **Cat**. **Original** restores the first design in either menu.
- The five left buttons adjust brightness, volume and mute. The rightmost lock button locks your Mac with Control–Command–Q. macOS may request Accessibility or Automation access for these controls.
- Close settings to keep the bar running. To start automatically, add `thisplay.app` to **Open at Login** in System Settings. Use **Quit thisplay** to exit.

The app uses a private AppKit interface to keep the strip visible across applications. A macOS update could change that behavior. It temporarily closes MTMR if running and attempts to reopen it on normal exit. Select **Restore Touch Bar** if the strip disappears after wake. System display sleep and dimming still apply.

## Reading the numbers

| Meter | What it measures |
| --- | --- |
| **5H** | Percentage used in the five-hour Codex quota window. If absent, the bar shows local tokens from the last five hours, including cached input. |
| **7D** | Percentage used in the weekly Codex quota window. A dash means there is no unexpired sample. |
| **CTX** | Approximate context usage from the latest request's total tokens divided by its reported context window. Background review calls are excluded from this estimate. |
| **CPU** | System-wide CPU activity between samples, shown beside the cat. |

Percentages come from the latest available Codex session events and can lag account activity on other devices. The app discards expired quota samples. Run `npm run status` for a terminal summary with sample and reset times.

## Import a ChatGPT export

Download your [ChatGPT data export](https://help.openai.com/en/articles/7260999), extract it **outside this repository**, and pass the conversation JSON files together.

```sh
npm run chatgpt-import -- "$HOME/Downloads/chatgpt-export"/conversations*.json
npm run status
```

Adjust the directory to match your extraction folder. The importer counts unique visible user messages across the supplied conversation mappings. Each import replaces the previous snapshot. The terminal summary and optional SwiftBar and Übersicht widgets display this count separately from the Touch Bar's Codex meters.

## Local data and privacy

The native collector reads JSONL files under `~/.codex/sessions`, or `$CODEX_HOME/sessions` when that variable is available to the process. It does not require an API key or upload conversations. These local paths retain their original names for compatibility.

| Path | Contents |
| --- | --- |
| `~/.cache/claude-touchbar/codex/index.json` | Session paths, file metadata, model names, timestamps, token counts and quota samples |
| `~/.config/claude-touch/chatgpt.json` | Imported message count and import time |
| `~/.config/claude-touch/style` | Selected bar style |

Keep session logs, exports and local caches out of Git. To uninstall the native app, quit it, remove its login item and move the app to Trash. The settings and cache above are shared with the optional widgets.

## Development

Run `npm test` to exercise the collector, import logic and MTMR preset merging using temporary fixtures. The native app lives in `native/`. The shared collector is in `scripts/codex.js`.

The [optional widgets](docs/widgets.md) include SwiftBar, Übersicht and an alternative MTMR layout inherited from [Claude Status Touch Bar](https://github.com/korrio/claude-status-touch-bar). They have a separate installer.

## Credits and license

The running cat uses original poses inspired by the [RunCat gallery](https://kyome22.github.io/RunCatLocalization/). ImageGen produced the wordmarks and icon, with [Macintosh Skeletal Filled](https://github.com/npwitk/Macintosh-Skeletal-Filled) as a lettering reference. The optional desktop pet uses [tamaclaude](https://github.com/thaitop/tamaclaude) artwork by Uthai Moolpak.

Independent project, unaffiliated with OpenAI or Apple. [MIT license](LICENSE).
