# Glance

Glance explains highlighted text in a floating desktop card. Select a passage in another app to get a streaming explanation, then ask follow-up questions in the same card. Glance Desktop is built with Tauri 2, Rust, and TypeScript. It connects to an existing local model server or a hosted OpenAI-compatible provider.

## Features

- **Live highlights.** Get an explanation when you select text in a supported app on macOS or Windows. Use the included Chrome or Edge extension for web pages.
- **Streaming explanations and follow-ups.** Choose Direct, Medium, or High to refresh the current explanation. Follow-up replies appear below it in the card.
- **Adjustable card.** Move and resize the card, or change its background and opacity. Text color adapts for contrast.
- **Optional tools.** Set per-app capture rules, get suggested next actions, compare two highlights, or save and recall related notes in an Obsidian vault. Each feature has a switch in Settings.

## Install from source

Install Git, Node.js 22.12 or later, Rust 1.93 or later, and the native build tools for your platform. The desktop build requires macOS 14 or later on Mac. [Tauri platform prerequisites](https://v2.tauri.app/start/prerequisites/)

```sh
git clone https://github.com/kpratihast/glance.git
cd glance/desktop
npm ci
npm run tauri -- dev
```

To build a macOS app for regular use, quit Glance and run these commands from the repository root after `npm ci`:

```sh
./scripts/setup-local-signing.sh
./scripts/build-desktop-macos.sh
open "build/Glance Desktop.app"
```

The signing setup runs once per checkout. For Windows and Linux preview bundles, run `npm run tauri -- build` from `desktop` on the target OS. Bundles appear under `desktop/src-tauri/target/release/bundle/`. On Linux, highlights come through the browser extension. See the [desktop guide](desktop/README.md) for platform requirements and extension pairing.

## First use

1. Open **Settings** and enter an API base URL, model ID, and an API key if your provider requires one. For a local server such as MLX or vLLM, use its API base URL, for example `http://127.0.0.1:8000/v1`, and the model it serves. Hosted providers use an HTTPS base URL.
2. On macOS, grant Accessibility access to **Glance Desktop**. On macOS or Windows, turn on **Live highlights**, switch to a supported app, and select some text. To use the browser extension, enable **Browser highlights** and follow the [pairing steps](desktop/README.md#browser-pairing).
3. Open **Ask a follow-up** after the explanation appears to continue the conversation.

Glance sends the selected passage and follow-up context to the configured provider. It stores API keys in the system credential store. The original Swift macOS prototype is in [Sources](Sources/).
