---
type: Design Decision
title: "One Tauri desktop client"
description: "Use a shared TypeScript card and Rust backend with small platform-specific capture adapters."
tags: [architecture, tauri]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: legacy
    resource: "https://github.com/kpratihast/glance/commit/dab8f9662f4532e6394ffb644400ead6e6d6d7bc805c46887571bbe74ae3c80f"
    title: "Removal of the Swift prototype"
  - id: readme
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md"
    title: "Installation guide and preview downloads"
  - id: ax
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m"
    title: "macOS Accessibility bridge"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: style
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/style.css"
    title: "Card styling and motion"
  - id: runtime
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs"
    title: "Tauri commands and request lifecycle"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: vault
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs"
    title: "Vault storage and related notes"
  - id: native
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs"
    title: "Native selection adapters"
  - id: rules
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs"
    title: "App rules and browser listener"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: ci
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/.github/workflows/desktop.yml"
    title: "Desktop packaging workflow"
---

Glance moved from a Swift-only prototype to Tauri 2 to support macOS, Windows and Ubuntu. The Swift package, tests and dedicated build scripts were retired in [dab8f96](https://github.com/kpratihast/glance/commit/dab8f9662f4532e6394ffb644400ead6e6d6d7bc805c46887571bbe74ae3c80f). The Objective-C bridge remains part of the macOS build.[^legacy][^readme][^ax]

## Responsibility split

| Layer | Responsibility |
| --- | --- |
| TypeScript and CSS | Render the [insight card](../requirements/insight-card.md), manage detail, drafts and history, and reject obsolete response updates.[^ui][^style] |
| Tauri and Rust | Own native commands, the tray, global shortcut, cancellation, [provider requests](inference.md), credentials and local persistence services.[^runtime][^provider][^vault] |
| Platform adapters | Convert eligible foreground selections into an app name and text. The [capture path](selection-capture.md) depends on OS and control support.[^native][^ax][^rules] |

## Consequence

One UI serves all three targets. Each platform still needs its own packaging and interaction checks. A successful installer build cannot establish that a third-party control exposes selected text. Track those limits in [distribution](distribution.md).[^guide][^ci]

[^legacy]: [Removal of the Swift prototype](https://github.com/kpratihast/glance/commit/dab8f9662f4532e6394ffb644400ead6e6d6d7bc805c46887571bbe74ae3c80f)
[^readme]: [Installation guide and preview downloads](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md)
[^ax]: [macOS Accessibility bridge](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^style]: [Card styling and motion](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/style.css)
[^runtime]: [Tauri commands and request lifecycle](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^vault]: [Vault storage and related notes](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs)
[^native]: [Native selection adapters](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs)
[^rules]: [App rules and browser listener](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^ci]: [Desktop packaging workflow](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/.github/workflows/desktop.yml)
