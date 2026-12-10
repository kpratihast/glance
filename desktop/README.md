# Glance Desktop

Glance Desktop uses a TypeScript card and a Rust Chat Completions client across desktop targets. See the [downloads and installation guide](../README.md#download-glance-desktop) for prebuilt packages and the [setup scripts](../README.md#build-from-source) for automatic dependency installation.

## First use

1. Open the gear menu. The default provider uses the existing MLX server at `http://127.0.0.1:8000/v1` with model `default_model`. You can also enter an OpenAI-compatible HTTPS base URL, model ID and optional key.
2. On macOS, move **Glance Desktop** to Applications in Finder before opening it. Choose **Settings → Check Permissions**. If access is missing, click **Request access** and enable the app in **System Settings → Privacy & Security → Device Control and Data Access** (called **Accessibility** on some versions). Turn on **Live highlights**, switch to an app that exposes its selection, and highlight at least three characters. Hold the selection steady until the insight starts streaming. Each new highlight gets its own insight.
3. Switch between **Direct**, **Medium** and **High** to regenerate the explanation for the current highlight. Expand **Ask a follow-up** below the detail buttons to type a question. Questions and streaming replies appear beneath the insight in the main reading area and remain visible when you close the composer. The thread stays with the highlight across detail changes. A new highlight or **Clear** resets the thread. **Stop** interrupts generation. **Clear** dismisses the current result and leaves live observation on. For a single highlight, press **Ctrl + Alt + Shift + G** in the source app (Alt is Option on Mac).
4. Drag the header to move the card or the bottom-right grip to resize it. Appearance settings preview the background color, opacity and matching text palette. At low opacity, the reading area and controls gain a contrasting backing. The composer animation respects the operating system’s reduced-motion setting. **×** hides the card and pauses observation. Use **Show Glance** in the tray to reopen it.

For each follow-up, Glance includes the highlight, the displayed explanation and up to six completed exchanges. It sends these to the configured provider and stores API keys in the system credential store per provider URL.

### If Live highlights is waiting for permission

Glance checks the running copy of the app. If macOS already shows the switch enabled but Glance reports missing access, remove the old entry with **−** and use **+** to add `/Applications/Glance Desktop.app` again. If you launched from Downloads, quit first and move the app in Finder. Reopen it from Applications.

When Live highlights is on and waiting, Glance checks permission every two seconds without reading selections or repeating the system prompt. Close Glance settings after granting access. Highlight a line in TextEdit to verify capture. Turning the switch off or hiding the card cancels retries. **Check Permissions** by itself leaves a paused session paused.

## Optional productivity features

Open the gear menu, choose the switches you want under **Productivity**, and select **Save settings**. All five start off. Settings persist across launches.

| Switch | How to use it |
| --- | --- |
| **App-specific highlights** | Choose the default for unlisted apps and add exceptions. **Automatic** follows the card’s Live highlights switch. **Shortcut only** allows explicit capture. **Off** skips selection capture, including the shortcut. Use the displayed application name on macOS or the executable name without its extension on Windows. Adding a rule after a highlight suggests the source app. |
| **Suggested next action** | Click the single suggestion below an explanation. Errors get a diagnostic question, messages get an action/owner/deadline question, requirements get an acceptance check, and other passages get an example. The answer streams in the follow-up thread. |
| **Pin and compare highlights** | Pin a passage, highlight a second one, then choose **Compare highlights**. The provider receives both passages for that comparison. The pin lasts until you clear it, change provider, disable the feature or quit. |
| **Obsidian recall** | Enter the absolute path of an existing vault. Expand **Save to Obsidian** on a highlight and optionally record what worked. Glance writes a Markdown note under the vault’s `Glance` folder. Later highlights show up to three related saved notes and their recorded outcomes. Click a title to open it in Obsidian. Matching uses shared words locally. New notes link to related Glance notes using wikilinks. |
| **Browser highlights** | Enable the switch to pair the included Chrome/Edge extension. Right-click selected text in a web page and choose **Explain with Glance**. This works independently of the card’s Live highlights switch. App-specific **Off** rules for the browser still apply. |

### Browser pairing

1. In Glance Settings, enable **Browser highlights** and choose **Show extension folder**.
2. In Chrome open `chrome://extensions` (Edge uses `edge://extensions`). Enable **Developer mode**, choose **Load unpacked**, and select the folder. The extension is also in `desktop/browser-extension` in the checkout.
3. Copy the pairing code from Glance into the extension’s toolbar popup, click **Pair**, and **Save settings** in Glance. The pairing code is separate from your model provider key.
4. Select text on an HTTP or HTTPS page and choose **Explain with Glance** from the context menu. The extension sends the selected passage and hostname to the local app, which uses your configured provider for inference. A badge on the extension indicates a pairing, connection, or app-rule error. Open the popup for details.

Turning the browser switch off closes the listener on loopback port 47831. After re-enabling it, pair with the new code. The extension menu stays installed in the browser. The browser path applies to web versions of apps such as Outlook, Teams and ChatGPT. Native clients still depend on the accessibility selection their controls expose.

## Build on your platform

Use Node.js 22.12+ and Rust 1.93+ with the native build tools for your OS. Windows needs the MSVC C++ toolchain and WebView2. Linux builds need WebKitGTK 4.1 and D-Bus development libraries, and saved credentials require a running Secret Service. [Tauri platform prerequisites](https://v2.tauri.app/start/prerequisites/)

From the project root, install the locked frontend dependencies and launch the development app:

```sh
cd desktop
npm ci
npm run tauri -- dev
```

On Windows or Linux, run `npm run tauri -- build` from `desktop` to build for that machine. Bundles are written under `src-tauri/target/release/bundle/`.

For daily use on macOS, quit the preview and run these commands from the project root after `npm ci`. Run `scripts/setup-local-signing.sh` first on a fresh checkout. The installer checks the signing requirement and refuses to replace a running preview. Use the same installed bundle across rebuilds for Accessibility.

```sh
scripts/build-desktop-macos.sh
open "build/Glance Desktop.app"
```

## Verification and migration status

| Platform | Selection input | Verified here |
| --- | --- | --- |
| macOS | Accessibility, global shortcut, live highlights | Signed ARM64 release. Cross-app highlight capture with a real Accessibility grant is pending. |
| Windows | UI Automation TextPattern, global shortcut, live highlights | Built the x64 NSIS installer on Windows. Desktop interaction still needs a Windows test. |
| Ubuntu 24.04 | Chrome or Edge extension | Installed the amd64 and arm64 packages and checked linked libraries. The arm64 app opened on an Ubuntu virtual display. |

The packaged macOS preview has a local development signature.

From `desktop`, run the frontend checks and Rust tests with:

```sh
npm run build
npm test
cargo test --locked --manifest-path src-tauri/Cargo.toml
cargo clippy --locked --manifest-path src-tauri/Cargo.toml --all-targets -- -D warnings
```

The UI tests cover independent switches, persistence, app rules on browser deliveries, comparisons and saved outcomes. Rust tests cover request construction, stream handling, app modes, browser pairing and related Markdown notes. A separate macOS test build exercised the extension worker with simulated context-menu clicks, the native loopback listener, two insights, a comparison, a suggested follow-up and recall from a temporary vault. It confirmed that disabling browser highlights closes the listener. With an MLX server listening on port 8000, the optional `cargo test --manifest-path src-tauri/Cargo.toml live_local_stream -- --ignored` sends a synthetic passage to it.
