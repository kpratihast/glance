---
type: Requirement
title: "Live highlights"
description: "Explain a stable selection in another app and keep watching as the user moves between passages."
tags: [capture, workflow]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: brief
    resource: "Glance project brief supplied by the user, Always-On Screen Insight Agent, section 1"
    title: "Original prototype goal and exclusions"
  - id: feedback
    resource: "Glance development chat, user requests about live highlights, persistence, detail and inline chat"
    title: "User feedback on the highlight workflow"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: native
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs"
    title: "Native selection adapters"
  - id: fixture
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt"
    title: "Synthetic first-use passages"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: runtime
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs"
    title: "Tauri commands and request lifecycle"
---

Select an error in a supported app and Glance should explain it without a copy, paste or window switch. Live capture starts paused. The original brief proposed watching the screen with a double Fn gesture. The current interaction uses an explicit switch and [selection adapters](../decisions/selection-capture.md).[^brief][^feedback][^ui][^native]

## Acceptance checks

1. Enable **Live highlights**. On macOS, a missing grant must enter [permission recovery](../decisions/macos-access.md) before capture. On Windows the foreground control must expose its selection.[^ui][^native]
2. Select the port conflict in the test fixture. After trimming, an automatic selection needs at least three characters. Two consecutive polls must agree on source and text. Leaving it selected should produce one explanation.[^fixture][^ui]
3. Open a [follow-up](follow-ups.md), then select the Python error. A new explanation should replace the thread without a return-to-live step. A late reply must not replace it.[^feedback][^ui]
4. Clear the card while live mode is on. The next selection should still work. Hide the card to pause automatic observation. The browser menu remains a separate explicit action when enabled.[^guide][^ui]

For one selection, press **Ctrl + Alt + Shift + G** in the source app when the shortcut is registered. The [app rules](optional-features.md) still apply. On Ubuntu use the paired browser menu.[^runtime][^guide]

[^brief]: Original prototype goal and exclusions.
[^feedback]: User feedback on the highlight workflow.
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^native]: [Native selection adapters](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs)
[^fixture]: [Synthetic first-use passages](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^runtime]: [Tauri commands and request lifecycle](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs)
