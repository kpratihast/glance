# Design decisions

* [One Tauri desktop client](desktop-runtime.md) - Use a shared TypeScript card and Rust backend with small platform-specific capture adapters.
* [Selection-first capture](selection-capture.md) - Use native selection APIs where supported and provide an explicit paired browser path for web content.
* [Reuse a configurable model endpoint](inference.md) - Connect to an existing OpenAI-compatible Chat Completions service using a base URL, model ID and optional key.
* [Stream only the current response](streaming.md) - Show partial text promptly and prevent superseded requests from overwriting newer explanations.
* [Local recall through Obsidian](vault.md) - Save selected outcomes as linked Markdown notes and retrieve related passages using local word overlap.
* [macOS permission recovery](macos-access.md) - Check the running app’s effective access and preserve the user’s intent while waiting for a grant.
* [GitHub preview distribution](distribution.md) - Deliver native packages through GitHub and distinguish release artifacts from later source changes.
