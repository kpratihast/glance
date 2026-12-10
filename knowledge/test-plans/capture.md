---
type: Test Plan
title: "Live selection and exclusion checks"
description: "Test automatic capture, explicit shortcuts, duplicate suppression and protected inputs."
tags: [capture, privacy, regression]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:39:11Z" }
sources:
  - id: fixture
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt"
    title: "Synthetic first-use passages"
  - id: native
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs"
    title: "Native selection adapters"
  - id: ax
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m"
    title: "macOS Accessibility bridge"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: rules
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs"
    title: "App rules and browser listener"
  - id: runtime
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs"
    title: "Tauri commands and request lifecycle"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: tests
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs"
    title: "UI regression tests with a simulated host"
---

Use TextEdit on macOS or a Windows editor that exposes selected text. Configure a test endpoint that counts requests, grant access, and open the synthetic first-use document. Reset the request count between cases. These checks exercise [live highlights](../requirements/live-highlights.md) and the [native adapters](../decisions/selection-capture.md).[^fixture][^native][^ax]

## Manual cases

| ID | Steps | Pass condition |
| --- | --- | --- |
| CAP-01 | Start paused. Select the Python line, clear it, enable live mode and select the port error for two seconds. Keep it selected for another two seconds. | Zero automatic requests while paused. Exactly one for the stable port selection. Focus stays in the editor and the switch remains on.[^ui][^guide] |
| CAP-02 | Select two ASCII characters, then three. Wait through two polls after each. Clear the selection through another two polls, then reselect the same three characters. | The short selection is ignored. Each separate stable three-character selection produces one request.[^ui] |
| CAP-03 | Select the Python error after the port response. Clear the selection, clear the card and select a third passage. Then hide the card and select again. | The Python explanation replaces the old result and persists after deselection. Clear preserves observation. Hide stops automatic requests.[^ui][^fixture] |
| CAP-04 | With live mode off and the registered shortcut available, select text and press Ctrl + Alt + Shift + G. Repeat under Shortcut only, then Off. | Explicit capture works for Automatic and Shortcut only. Off yields no request. Test automatic capture separately under both restrictions.[^rules][^runtime] |
| CAP-05 | Use a dummy password field, then a control that exposes no selection. Finally select only a short phrase between two unique sentinel strings in ordinary text. | Protected and unsupported controls yield no passage. Only the selected phrase reaches the endpoint. Neither surrounding sentinel appears.[^native][^ax][^provider] |
| CAP-06 | Select 2,100 ASCII characters ending in a unique suffix. Inspect the selected passage in the request. | At most 2,000 characters are sent and the trailing suffix is absent.[^ui][^native][^ax] |

## Coverage

Rust tests exercise app modes and UI tests simulate permission recovery. Record real foreground behavior and request counts separately. Treat a selection escaping an exclusion as a [privacy failure](../requirements/privacy.md).[^tests][^rules]

[^fixture]: [Synthetic first-use passages](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt)
[^native]: [Native selection adapters](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs)
[^ax]: [macOS Accessibility bridge](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^rules]: [App rules and browser listener](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs)
[^runtime]: [Tauri commands and request lifecycle](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^tests]: [UI regression tests with a simulated host](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs)
