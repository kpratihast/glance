---
type: Requirement
title: "Selection and data boundaries"
description: "Limit capture to supported selections and make provider transmission and durable storage explicit."
tags: [privacy, storage]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: readme
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md"
    title: "Installation guide and preview downloads"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: rules
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs"
    title: "App rules and browser listener"
  - id: ax
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m"
    title: "macOS Accessibility bridge"
  - id: native
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs"
    title: "Native selection adapters"
  - id: browser
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/browser-extension/worker.js"
    title: "Browser context menu and encrypted delivery"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: vault
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs"
    title: "Vault storage and related notes"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
---

Enabling [live highlights](live-highlights.md) authorizes automatic processing of eligible selections. A remote [provider](../decisions/inference.md) receives those passages without another confirmation for each highlight. Use app exclusions before selecting sensitive text.[^readme][^ui][^rules]

## What crosses each boundary

| Boundary | Data and control |
| --- | --- |
| Source app to Glance | The native adapters request selected text, skip recognized password controls and check the foreground process. The card caps the passage at 2,000 characters. A control that exposes no selection can yield no result.[^ax][^native][^ui] |
| Browser to desktop | An explicit menu action sends the passage, browser and hostname over the paired local connection. The provider prompt uses the passage. The hostname stays in the source label.[^browser][^rules][^provider] |
| Desktop to model | An ordinary explanation sends the passage and instructions. Follow-ups include conversation context. Comparison sends both excerpts. The prompt treats the passage as quoted material.[^provider] |
| Desktop to storage | Provider credentials use the system credential store. Preferences, including keyed URL markers, and feature configuration use local storage. A user-initiated [vault save](../decisions/vault.md) writes a durable Markdown note.[^provider][^ui][^vault] |

## Limits

The default rules permit eligible apps. Password-field checks cannot classify every sensitive passage. Pausing automatic capture leaves explicit shortcuts and any enabled browser action available. Use Off rules for excluded sources.[^rules][^native][^ax][^guide]

[^readme]: [Installation guide and preview downloads](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^rules]: [App rules and browser listener](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs)
[^ax]: [macOS Accessibility bridge](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m)
[^native]: [Native selection adapters](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs)
[^browser]: [Browser context menu and encrypted delivery](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/browser-extension/worker.js)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^vault]: [Vault storage and related notes](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
