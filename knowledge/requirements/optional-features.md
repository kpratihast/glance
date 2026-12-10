---
type: Requirement
title: "Optional productivity features"
description: "Let users enable five independent tools without changing the default highlight workflow."
tags: [settings, productivity]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: options
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/features.ts"
    title: "Feature defaults and suggested actions"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: tests
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs"
    title: "UI regression tests with a simulated host"
  - id: rules
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs"
    title: "App rules and browser listener"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: vault
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs"
    title: "Vault storage and related notes"
---

All five switches start off. **Save settings** persists them. **Cancel** leaves the saved configuration alone. A feature that fails to initialize should report the problem while the remaining features continue to work.[^options][^ui][^tests]

## Controls and expected behavior

| Switch | Behavior when enabled |
| --- | --- |
| App-specific highlights | Apply a default and named exceptions. Automatic follows the live switch, Shortcut only requires explicit capture, and Off blocks both paths.[^rules][^guide] |
| Suggested next action | Offer one contextual question. Clicking it starts a [follow-up](follow-ups.md). An error suggests a diagnostic question.[^options][^ui] |
| Pin and compare highlights | Retain one passage across selections. An explicit comparison sends both excerpts. Clearing the pin, changing provider or disabling comparison removes the pin.[^guide][^provider] |
| Obsidian recall | Save an explanation and optional outcome on demand. Show up to three [related notes](../decisions/vault.md) on later highlights.[^vault][^guide] |
| Browser highlights | Pair the [browser extension](../decisions/selection-capture.md) for a context-menu action independent of live mode. Turning it off closes the listener.[^guide][^rules] |

## Acceptance check

Set a browser rule to Off, then invoke the paired menu. The passage must be rejected. Change that rule to Shortcut only and repeat. Explicit delivery should work while automatic observation remains paused.[^rules][^tests]

[^options]: [Feature defaults and suggested actions](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/features.ts)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^tests]: [UI regression tests with a simulated host](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs)
[^rules]: [App rules and browser listener](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^vault]: [Vault storage and related notes](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs)
