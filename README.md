# Glance

Glance explains highlighted text in a floating desktop card. Select a passage in another app to get a streaming explanation, then ask follow-up questions in the same card. Glance Desktop is built with Tauri 2, Rust, and TypeScript. It connects to an existing local model server or a hosted OpenAI-compatible provider.

![Glance explains a voting rule in the Raft PDF, expands the answer from Direct to Medium, answers a follow-up and compares passages. In a browser, the reader chooses Explain with Glance to see why a rise from 60% to 66% is a 10% relative increase.](assets/glance-demo.gif)

*This walkthrough uses scripted replies, the original pages from [section 5.2 of the Raft paper](https://raft.github.io/raft.pdf#page=6) by Diego Ongaro and John Ousterhout, and a fictional article about guest checkout. To try both examples, enable **Pin and compare highlights** in Settings and [pair the Chrome or Edge extension](desktop/README.md#browser-pairing).*

See the [requirements and design decisions](knowledge/index.md) for platform limits and the differences between the published preview and the current source. The [test plans](knowledge/test-plans/index.md) include a smoke test, regression cases and a run report template. Open `knowledge/viz.html` locally to explore the interactive graph offline.

## Features

- **Live highlights.** Get an explanation when you select text in a supported app on macOS or Windows. Use the included Chrome or Edge extension for web pages.
- **Streaming explanations and follow-ups.** Choose Direct, Medium, or High to refresh the current explanation. Follow-up replies appear below it in the card.
- **Adjustable card.** Move and resize the card, or change its background and opacity. Text color adapts for contrast.
- **Optional tools.** Set per-app capture rules, get suggested next actions, compare two highlights, or save and recall related notes in an Obsidian vault. Each feature has a switch in Settings.

## Download Glance Desktop

Choose a [Glance Desktop 0.1.0 preview](https://github.com/kpratihast/glance/releases/tag/v0.1.0-preview.1) download for your machine. Each package includes the Chrome and Edge extension.

| Platform | Package | Install |
| --- | --- | --- |
| Ubuntu 24.04, Intel or AMD | [glance-ubuntu-amd64.deb](https://github.com/kpratihast/glance/releases/download/v0.1.0-preview.1/glance-ubuntu-amd64.deb) | Use APT as shown below. |
| Ubuntu 24.04, ARM64 | [glance-ubuntu-arm64.deb](https://github.com/kpratihast/glance/releases/download/v0.1.0-preview.1/glance-ubuntu-arm64.deb) | Use APT as shown below. |
| Windows x64 | [glance-windows-x64-setup.exe](https://github.com/kpratihast/glance/releases/download/v0.1.0-preview.1/glance-windows-x64-setup.exe) | Run the installer. It downloads WebView2 if needed. |
| macOS 14+, Apple Silicon or Intel | [glance-macos-universal.zip](https://github.com/kpratihast/glance/releases/download/v0.1.0-preview.1/glance-macos-universal.zip) | Extract the app, move it to Applications, and open it. |

These preview builds use an ad hoc signature on macOS and an unsigned installer on Windows. macOS Gatekeeper or Windows SmartScreen may flag the download.

### Ubuntu installation

Run the following in the folder containing the downloaded `.deb`. The command selects the package for your CPU. APT installs missing runtime libraries, including WebKitGTK 4.1, GTK 3, Ayatana AppIndicator, D-Bus, libxdo, XDG utilities, and CA certificates. The package recommends GNOME Keyring for saving API keys.

```bash
sudo apt update
sudo apt install "./glance-ubuntu-$(dpkg --print-architecture).deb"
glance-desktop
```

On Ubuntu, turn on **Settings → Browser highlights** and pair the included Chrome or Edge extension. Select text on a web page, right-click it, and choose **Explain with Glance**. [Browser pairing guide](desktop/README.md#browser-pairing)

## Build from source

Install Git to clone the repository, or extract the source ZIP. Run the setup command for your platform from the project root. The scripts check for missing tools, install dependencies, and use the project's npm and Cargo lockfiles.

```sh
git clone https://github.com/kpratihast/glance.git
cd glance
```

| Platform | Run from source | Build an installer |
| --- | --- | --- |
| Ubuntu 24.04 | `./scripts/setup-ubuntu.sh --dev` | `./scripts/setup-ubuntu.sh --build` |
| Windows x64, PowerShell | `.\scripts\setup-windows.ps1` | `.\scripts\setup-windows.ps1 -Build` |
| macOS 14+ | `./scripts/setup-macos.sh` | The same command builds and opens the locally signed app. |

Run `./scripts/setup-ubuntu.sh` without arguments to prepare and verify Ubuntu dependencies on their own. Ubuntu and Windows installers appear under `desktop/src-tauri/target/release/bundle/`. The macOS script installs to `build/Glance Desktop.app`. Quit the existing copy before rebuilding.

### Dependencies

- **All source builds** use Node.js 22.12+ with npm and Rust 1.93+ with Cargo. The Ubuntu and macOS scripts fetch a checksum-verified Node.js 24 archive and use rustup when the installed toolchains are missing or too old. JavaScript and Rust dependencies are pinned in [package-lock.json](desktop/package-lock.json) and [Cargo.lock](desktop/src-tauri/Cargo.lock).
- **Ubuntu** uses APT and sudo. The setup script checks `git`, `ca-certificates`, `curl`, `wget`, `file`, `xz-utils`, `build-essential`, `pkg-config`, `libssl-dev`, `libgtk-3-dev`, `libwebkit2gtk-4.1-dev`, `libxdo-dev`, `libayatana-appindicator3-dev`, `librsvg2-dev`, `libdbus-1-dev`, `xdg-utils`, and `gnome-keyring`. Saving API keys requires an unlocked Secret Service in your desktop session.
- **Windows** uses WinGet from Microsoft App Installer to install missing Node.js, Rustup, Visual Studio C++ Build Tools with the Windows SDK, and the Edge WebView2 Runtime. Rust uses the x64 MSVC toolchain.
- **macOS** uses Xcode Command Line Tools, including Clang, the macOS SDK, and Git. If the tools are missing, complete the Apple installer and rerun the script. The build uses a local signing identity stored under `.local-signing/`.

See the [desktop guide](desktop/README.md#build-on-your-platform) and [Tauri platform prerequisites](https://v2.tauri.app/start/prerequisites/) for manual setup.

## First use

1. Open **Settings** and enter an API base URL, model ID, and an API key if your provider requires one. For a local server such as MLX or vLLM, use its API base URL, for example `http://127.0.0.1:8000/v1`, and the model it serves. Hosted providers use an HTTPS base URL.
2. On macOS, grant Accessibility access to **Glance Desktop**. On macOS or Windows, turn on **Live highlights**, switch to a supported app, and select some text. To use the browser extension, enable **Browser highlights** and follow the [pairing steps](desktop/README.md#browser-pairing).
3. Open **Ask a follow-up** after the explanation appears to continue the conversation.

Glance sends the selected passage and follow-up context to the configured provider. It stores API keys in the system credential store.
