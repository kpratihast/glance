---
type: Requirement
title: "Follow-up conversation"
description: "Keep follow-up questions and streamed replies attached to the current passage in the main card."
tags: [conversation, context]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: feedback
    resource: "Glance development chat, user requests about live highlights, persistence, detail and inline chat"
    title: "User feedback on the highlight workflow"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: style
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/style.css"
    title: "Card styling and motion"
  - id: tests
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs"
    title: "UI regression tests with a simulated host"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: fixture
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt"
    title: "Synthetic first-use passages"
---

A highlight starts the conversation. After the first explanation completes, the user can expand **Ask a follow-up**. Closing the composer leaves the question and answer visible in the [card](insight-card.md). The composer transition respects reduced-motion settings.[^feedback][^ui][^style][^tests]

## Context boundaries

* Send the selected passage, displayed explanation, up to six completed exchanges in order and the new question. The six-turn bound applies to model context. The visible thread can be longer.[^provider][^ui]
* Changing detail refreshes the explanation and retains the thread. A different highlight or **Clear** discards the conversation and draft. A comparison uses two excerpts in its own request.[^guide][^ui][^provider]
* While a reply is [streaming](../decisions/streaming.md), prevent a second submission. Only a completed exchange enters history.[^ui]

## Example

Highlight the missing Python module in the fixture. Ask which interpreter to check, collapse the composer, then select the port error. The new request must contain no Python conversation. This checks the boundary between two selections.[^fixture][^tests][^provider]

[^feedback]: User feedback on the highlight workflow.
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^style]: [Card styling and motion](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/style.css)
[^tests]: [UI regression tests with a simulated host](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^fixture]: [Synthetic first-use passages](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt)
