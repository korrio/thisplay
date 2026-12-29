# Optional macOS widgets

Use these integrations for a SwiftBar menu, an Übersicht desktop chart or a text-based MTMR layout. The standalone thisplay app has its own Touch Bar and menu. Quit it before using MTMR.

The installer requires Homebrew and npm. It installs missing apps, copies a runtime into `~/.local/share/claude-status-touch-bar`, updates SwiftBar and Übersicht, merges MTMR buttons, registers login agents and restarts the three apps. It backs up the previous MTMR preset as `items.json.bak`. The runtime path is shared with Claude Status Touch Bar. Installing here replaces that runtime.

```sh
npm run provider -- codex
npm run install_widgets
```

SwiftBar shows current quota samples, reset times and the optional ChatGPT export count. Übersicht adds 24-hour token activity and a quota chart. Enable Interaction in Übersicht to expand the chart. MTMR shows compact text meters and may require Accessibility access.

The provider selection affects these integrations only. To use the inherited Claude Code integrations, run `npm run provider -- claude` and reinstall the widgets. That mode uses ccusage, accesses Claude credentials to request usage from Anthropic, and installs desktop pet hooks in Claude settings. Switch back with `npm run provider -- codex`.

The generated pet frames in `ubersicht/claude-status.widget/lib/pet-frames.js` are derived from [tamaclaude](https://github.com/thaitop/tamaclaude), copyright 2026 Uthai Moolpak, under the [MIT license](../LICENSE).
