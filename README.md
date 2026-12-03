# Glance

Glance explains highlighted text in a floating desktop card. Select a passage in another app to get a streaming explanation, then ask follow-up questions in the same card. Glance Desktop is built with Tauri 2, Rust, and TypeScript. It connects to an existing local model server or a hosted OpenAI-compatible provider.

![Selecting “Start with a 5% canary rollout” opens an explanation in Glance. A follow-up asks which metrics to watch.](assets/glance-demo.gif)

*The demo uses a sample release note and scripted replies in the Glance interface.*

## Features

- **Live highlights.** Get an explanation when you select text in a supported app on macOS or Windows. Use the included Chrome or Edge extension for web pages.
- **Streaming explanations and follow-ups.** Choose Direct, Medium, or High to refresh the current explanation. Follow-up replies appear below it in the card.
- **Adjustable card.** Move and resize the card, or change its background and opacity. Text color adapts for contrast.
- **Optional tools.** Set per-app capture rules, get suggested next actions, compare two highlights, or save and recall related notes in an Obsidian vault. Each feature has a switch in Settings.

## Install from source

Install Git, Node.js 22.12 or later, and Rust 1.93 or later. Clone the repository, then run the commands for your platform from the `glance` directory.

```sh
git clone https://github.com/kpratihast/glance.git
cd glance
```

### Ubuntu 24.04 LTS

Run these commands in a terminal in your desktop session. The packages provide the compiler, WebKitGTK, system tray, and D-Bus libraries used by Glance. [Tauri Linux prerequisites](https://v2.tauri.app/start/prerequisites/#linux)

```bash
sudo apt update
sudo apt install build-essential pkg-config curl wget file libssl-dev \
  libwebkit2gtk-4.1-dev libxdo-dev libayatana-appindicator3-dev \
  librsvg2-dev libdbus-1-dev
cd desktop
npm ci
npm run tauri -- dev
```

On Ubuntu, enable **Browser highlights** in Settings, pair the Chrome or Edge extension, then select text on a web page and right-click **Explain with Glance**. [Browser pairing guide](desktop/README.md#browser-pairing)

### Windows

Install the Microsoft C++ Build Tools with the **Desktop development with C++** workload, the Rust MSVC toolchain, and the Microsoft Edge WebView2 Runtime. Run the following in PowerShell. [Tauri Windows prerequisites](https://v2.tauri.app/start/prerequisites/#windows)

```powershell
cd desktop
npm.cmd ci
npm.cmd run tauri -- dev
```

Turn on **Live highlights** and select text in an app that exposes its selection through Windows UI Automation.

### macOS 14 or later

Install the Xcode Command Line Tools. To build and launch the locally signed app, quit any running copy of Glance Desktop and run the following commands.

```sh
npm --prefix desktop ci
./scripts/setup-local-signing.sh
./scripts/build-desktop-macos.sh
open "build/Glance Desktop.app"
```

The signing setup runs once per checkout. See the [desktop guide](desktop/README.md#build-on-your-platform) for development mode on macOS and packaging on Windows or Linux.

## First use

1. Open **Settings** and enter an API base URL, model ID, and an API key if your provider requires one. For a local server such as MLX or vLLM, use its API base URL, for example `http://127.0.0.1:8000/v1`, and the model it serves. Hosted providers use an HTTPS base URL.
2. On macOS, grant Accessibility access to **Glance Desktop**. On macOS or Windows, turn on **Live highlights**, switch to a supported app, and select some text. To use the browser extension, enable **Browser highlights** and follow the [pairing steps](desktop/README.md#browser-pairing).
3. Open **Ask a follow-up** after the explanation appears to continue the conversation.

Glance sends the selected passage and follow-up context to the configured provider. It stores API keys in the system credential store. The original Swift macOS prototype is in [Sources](Sources/).
