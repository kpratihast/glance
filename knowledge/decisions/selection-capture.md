---
type: Design Decision
title: "Selection-first capture"
description: "Use native selection APIs where supported and provide an explicit paired browser path for web content."
tags: [capture, browser, accessibility]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: brief
    resource: "Glance project brief supplied by the user, Always-On Screen Insight Agent, section 1"
    title: "Original prototype goal and exclusions"
  - id: feedback
    resource: "Glance development chat, user requests about live highlights, persistence, detail and inline chat"
    title: "User feedback on the highlight workflow"
  - id: native
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs"
    title: "Native selection adapters"
  - id: ax
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m"
    title: "macOS Accessibility bridge"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: runtime
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs"
    title: "Tauri commands and request lifecycle"
  - id: browser
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/browser-extension/worker.js"
    title: "Browser context menu and encrypted delivery"
  - id: rules
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs"
    title: "App rules and browser listener"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
---

The original screen-watching brief evolved into a [live highlight](../requirements/live-highlights.md) workflow. The implementation reads a selected passage and leaves unsupported fields alone. A permission grant allows the API call, but each app decides what its controls expose.[^brief][^feedback][^native][^ax][^guide]

## Capture paths

| Environment | Mechanism | Limit |
| --- | --- | --- |
| macOS | Read the focused element’s selected text with Accessibility after [checking access](macos-access.md). | Missing attributes yield no text. The foreground process must still match.[^ax][^ui] |
| Windows | Query UI Automation TextPattern and read the first selected range. | Controls without TextPattern and password fields yield no usable passage.[^native] |
| Ubuntu | Use the paired Chrome or Edge menu. | Native desktop live capture and the global shortcut are unavailable.[^guide][^runtime] |

Automatic capture polls every 400 ms while Glance lacks focus. It skips Settings, ignores overlapping reads and requires the same app and passage twice. This reduces requests while a drag is still changing. A selection that disappears between samples can be missed.[^ui]

## Browser fallback

On an HTTP or HTTPS page, **Explain with Glance** sends a user-selected passage, browser and hostname. A pairing code supplies the AES-GCM key for delivery to the loopback listener on port 47831. The listener checks the paired payload and browser rule. Disabling the switch closes it. Re-enabling requires pairing again.[^browser][^rules][^guide]

This gives web versions of Teams, Outlook and ChatGPT a path when native selection is unavailable. It does not add capture support to their desktop controls. The [privacy boundary](../requirements/privacy.md) still applies to the resulting model request.[^guide][^provider]

[^brief]: Original prototype goal and exclusions.
[^feedback]: User feedback on the highlight workflow.
[^native]: [Native selection adapters](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs)
[^ax]: [macOS Accessibility bridge](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^runtime]: [Tauri commands and request lifecycle](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs)
[^browser]: [Browser context menu and encrypted delivery](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/browser-extension/worker.js)
[^rules]: [App rules and browser listener](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
