---
type: Design Decision
title: "Stream only the current response"
description: "Show partial text promptly and prevent superseded requests from overwriting newer explanations."
tags: [inference, streaming, reliability]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: feedback
    resource: "Glance development chat, user report of earlier responses replacing new output after validation errors"
    title: "User report of stale responses"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: runtime
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs"
    title: "Tauri commands and request lifecycle"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
---

A user reported an earlier answer returning when a response failed validation. The current implementation assigns each generation an ID. The UI accepts chunks, completions and errors only for that ID. Rust cancels the preceding active request when it admits a new one.[^feedback][^ui][^runtime]

## Outcomes

| Event | Expected result |
| --- | --- |
| Content arrives | Append visible content deltas to the current target. Ignore separate reasoning fields.[^provider][^ui] |
| Stream ends | Accept nonempty text after a normal stop or the stream completion marker. Detail word counts are prompt targets. The hard text ceiling is 8,000 characters.[^provider] |
| Provider fails midstream | Keep this request’s partial text and indicate an incomplete response. An interrupted turn stays out of completed [follow-up history](../requirements/follow-ups.md).[^ui][^provider] |
| Another selection wins | Reset the old context, cancel its work and ignore late events. The new result owns the card.[^ui][^runtime] |

## Operational limits

The in-process request budget allows 12 starts per rolling minute and 300 per rolling hour. A rejected request reports the limit. Short selections that change rapidly can still consume budget once they satisfy the [capture checks](selection-capture.md).[^runtime][^ui]

## Regression check

Start an explanation, select a second passage while the first is streaming and interrupt the second response. The card should show only the second passage and any partial reply belonging to it. The provider tests cover interrupted streams. This sequence also exercises the UI ownership guard.[^provider][^ui]

[^feedback]: User report of stale responses.
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^runtime]: [Tauri commands and request lifecycle](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
