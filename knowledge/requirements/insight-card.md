---
type: Requirement
title: "Persistent insight card"
description: "Keep the explanation visible, readable and adjustable while the user works in the source app."
tags: [appearance, interaction]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: feedback
    resource: "Glance development chat, user requests about live highlights, persistence, detail and inline chat"
    title: "User feedback on the highlight workflow"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: config
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/tauri.conf.json"
    title: "Window and package configuration"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: theme
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/theme.ts"
    title: "Appearance and contrast"
  - id: tests
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs"
    title: "UI regression tests with a simulated host"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: html
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/index.html"
    title: "Card controls and settings"
---

The floating card keeps its last explanation after the selection clears. The user can move it by the header and resize it in both directions from the bottom-right grip. The initial selection should leave focus in the source app.[^feedback][^guide][^config][^ui]

## Acceptance checks

* Change background and opacity in Settings. Preview the contrast of text and controls, then cancel to restore the prior palette. Save to reuse the new appearance on the next launch.[^theme][^tests][^ui]
* Change **Direct**, **Medium** or **High** after an explanation arrives. Regenerate from the retained passage without asking the user to select it again. The [provider](../decisions/inference.md) receives approximate targets of 20, 60 and 140 words respectively.[^ui][^provider]
* **Stop** interrupts generation. **Clear** empties the content, draft, conversation and pin. **Hide** pauses automatic observation. These actions serve different purposes during [live use](live-highlights.md).[^ui][^guide]

The response and [follow-up thread](follow-ups.md) share the reading area. An app name or hostname identifies the source for rules and related features. The card displays the excerpt without an extra app-name heading.[^html][^ui]

[^feedback]: User feedback on the highlight workflow.
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^config]: [Window and package configuration](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/tauri.conf.json)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^theme]: [Appearance and contrast](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/theme.ts)
[^tests]: [UI regression tests with a simulated host](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^html]: [Card controls and settings](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/index.html)
