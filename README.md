<p align="center">
  <img src="docs/images/cover.png" width="100%" alt="thisplay">
</p>

# thisplay · ChatGPT and Codex for the MacBook Pro Touch Bar

See how much of your Codex quota you've used, check the context window, and adjust brightness or volume without leaving your editor. A running cat speeds up as CPU usage rises.

**thisplay reads local Codex sessions every 30 seconds.** ChatGPT conversation history is a separate, optional import. The app cannot show a live ChatGPT web message limit.

## Download and install

**[Guided installer (.pkg)](https://github.com/korrio/thisplay/releases/download/v1.0.4/thisplay-1.0.4-universal.pkg)** · [Drag-and-drop disk image (.dmg)](https://github.com/korrio/thisplay/releases/download/v1.0.4/thisplay-1.0.4-universal.dmg) · [Release notes and SHA-256](https://github.com/korrio/thisplay/releases/tag/v1.0.4)

Requires a MacBook Pro with a Touch Bar running macOS 14 or later. Both downloads include the same universal app for Apple silicon and Intel. No Terminal, Xcode or separate Node installation is needed.

1. Quit any previous copy of thisplay. Choose one download.
2. For the **PKG**, open the installer and follow the prompts to install in Applications. For the **DMG**, drag **thisplay** to **Applications** and eject the disk image.
3. Launch **thisplay** from Applications. Click the rainbow **tp** menu bar icon to choose a style.

The installer package is unsigned. The app is ad-hoc signed and has not been notarized by Apple. If macOS cannot verify the developer, see [Apple’s first-open instructions](https://support.apple.com/en-us/102445). Only choose **Open Anyway** if you trust the download. Do not override a malware or damage warning.

## Build from source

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

<p align="center">
  <img src="docs/images/styles.png" width="724" alt="Five Touch Bar styles with thisplay and Aquario beside stacked 7D and CTX meters. Rainbow is selected.">
</p>

**Preview from the main branch.** When no five-hour quota is available, Aquario types out beside the thisplay logo. The weekly and context bars shrink to fit. The animation below uses sample data and shows weekly usage rising from 36% to 46%.

Build from source to try this layout. The v1.0.4 downloads above use the previous layout.

![Rainbow Touch Bar with the Aquario type-on animation and a weekly quota update from 36% to 46%](docs/images/percentage.gif)

- Tap the wordmark on the Touch Bar or click it in Settings to open **About thisplay**. You can also open it from the menu bar.
- Tap a graph or click the menu bar icon to open the Touch Bar style picker. Choose **Text**, **Continuous**, **Segmented**, **Rainbow** or **Aurora**. Aurora animates the color inside the measured portion of each bar.
- When a displayed percentage changes, its bar eases to the new value. A brief highlight and ↑ or ↓ show the direction, even for a one-point change. Reduce Motion turns off these transitions.
- Choose **06 Default macOS** to release the Touch Bar back to the system. Use the thisplay menu bar icon to restore a custom style. Your selection persists across launches.

<img src="docs/images/cat.gif" width="96" align="right" alt="Sprint cat running on the Touch Bar">

### Running cat

The cat runs faster as CPU usage rises. This preview loops at a fixed speed.
- Tap the cat to open **Choose a cat** with live previews of Sprint, Original, RunCat Style and Rainbow Comet. The menu bar also has a **Choose Cat** command.
- Choose a wordmark under **Logo** and a running animation under **Cat**. **Original** restores the first design in either menu.

### Controls and startup

- The date next to the cat shows the day and month above the year in your Mac’s local time zone. The five left buttons adjust brightness, volume and mute. The rightmost lock button locks your Mac with Control–Command–Q. macOS may request Accessibility or Automation access for these controls.
- Close settings to keep the bar running. To start automatically, add `thisplay.app` to **Open at Login** in System Settings. Use **Quit thisplay** to exit.

The app uses a private AppKit interface to keep the strip visible across applications. A macOS update could change that behavior. It temporarily closes MTMR if running and attempts to reopen it on normal exit. Select **Restore Touch Bar** if the strip disappears after wake. System display sleep and dimming still apply.

## Reading the numbers

| Meter | What it measures |
| --- | --- |
| **5H** | Percentage used in the five-hour Codex quota window. Without a sample, the thisplay wordmark appears beside a divider and the [Aquario animation](https://spinbase-animation.web.app/aquario-loading.json). The stacked charts resize to fit. Reduce Motion keeps the logos still. Local token totals remain available via `npm run status`. |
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

Run `npm test` to exercise the collector, import logic and MTMR preset merging using temporary fixtures. Run `npm run release:mac` to compile both architectures, run the Swift transition tests, verify the pinned Node downloads and create a PKG installer, a DMG and SHA-256 checksums under `build/`. The native app lives in `native/`. The shared collector is in `scripts/codex.js`.

The [optional widgets](docs/widgets.md) include SwiftBar, Übersicht and an alternative MTMR layout inherited from [Claude Status Touch Bar](https://github.com/korrio/claude-status-touch-bar). They have a separate installer.

## Credits and license

The running cat uses original poses inspired by the [RunCat gallery](https://kyome22.github.io/RunCatLocalization/). ImageGen produced the wordmarks and icon, with [Macintosh Skeletal Filled](https://github.com/npwitk/Macintosh-Skeletal-Filled) as a lettering reference. The optional desktop pet uses [tamaclaude](https://github.com/thaitop/tamaclaude) artwork by Uthai Moolpak.

Independent project, unaffiliated with OpenAI or Apple. [MIT license](LICENSE).
