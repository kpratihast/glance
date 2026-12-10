---
type: Test Plan
title: "Card and conversation checks"
description: "Test persistent display, detail regeneration, follow-up context and replacement by a new selection."
tags: [card, chat, usability]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:39:11Z" }
sources:
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: fixture
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt"
    title: "Synthetic first-use passages"
  - id: theme
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/theme.ts"
    title: "Appearance and contrast"
  - id: tests
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs"
    title: "UI regression tests with a simulated host"
  - id: config
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/tauri.conf.json"
    title: "Window and package configuration"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: style
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/style.css"
    title: "Card styling and motion"
---

Use a working [capture path](capture.md), a test provider that records synthetic prompts, and two distinct errors from the fixture. Start at Medium detail. Run the display cases against both light and dark desktop backgrounds.[^guide][^fixture][^theme]

## Manual cases

| ID | Steps | Pass condition |
| --- | --- | --- |
| CARD-01 | Drag the header, then resize horizontally and vertically. Change background and opacity. Cancel once, then save and relaunch. | The [card](../requirements/insight-card.md) moves and resizes. Controls and text remain legible. Cancel restores the old palette and saved appearance survives relaunch.[^tests][^theme][^config] |
| CARD-02 | Highlight the Python error once. Change Medium to Direct, then High. Inspect each completed request. | The same passage is reused with approximate word targets of 60, 20 and 140 respectively. Do not fail readable answers solely for word count.[^provider][^ui] |
| CARD-03 | Expand Ask a follow-up. Ask which interpreter to check, collapse during streaming and reopen. Repeat with reduced motion enabled. | The reply stays in the main reader. Closing the input preserves the thread. The transition respects reduced motion.[^tests][^style][^ui] |
| CARD-04 | Complete seven numbered questions, change detail and ask an eighth. Inspect its prompt. | The visible [conversation](../requirements/follow-ups.md) survives regeneration. The prompt includes the updated explanation, turns two through seven in order and question eight.[^ui][^provider] |
| CARD-05 | Leave an unsent draft after chatting. Select the port error in the editor without clearing. Then press Clear and select a third passage. | The new selection replaces the thread and draft automatically. No old conversation is sent. Clear empties the card while observation continues.[^ui][^guide] |

## Coverage

Automated UI tests exercise streamed replies, composer visibility and palette persistence. Use [stream interruption cases](provider-streaming.md) to check races that a completed-response walkthrough can miss.[^tests]

[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^fixture]: [Synthetic first-use passages](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt)
[^theme]: [Appearance and contrast](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/theme.ts)
[^tests]: [UI regression tests with a simulated host](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs)
[^config]: [Window and package configuration](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/tauri.conf.json)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^style]: [Card styling and motion](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/style.css)
