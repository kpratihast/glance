---
type: Test Plan
title: "macOS permission regression"
description: "Reproduce the stale-grant incident and test waiting, cancellation and recovery on the installed build."
tags: [macos, permissions, regression]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:39:11Z" }
sources:
  - id: preview
    resource: "https://github.com/kpratihast/glance/blob/cbe56351661f45395fff38cc4937bc5f207aeb4bf8d999a3fffcbf63ec7fa478/desktop/src/main.ts"
    title: "Preview selection and error handling"
  - id: incident
    resource: "Glance development chat, GitHub preview installation and two TextEdit selections after refreshing macOS access"
    title: "Observed permission failure and recovery"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: runtime
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs"
    title: "Tauri commands and request lifecycle"
  - id: html
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/index.html"
    title: "Card controls and settings"
  - id: tests
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs"
    title: "UI regression tests with a simulated host"
  - id: ax
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m"
    title: "macOS Accessibility bridge"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: fixture
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt"
    title: "Synthetic first-use passages"
---

Use a disposable macOS test profile, the candidate ZIP and TextEdit. Record the running app path and build. The old [preview](../decisions/distribution.md) cleared the switch on denial. The [recovery design](../decisions/macos-access.md) in source revision `a747d2d` checks the running copy directly.[^preview][^incident][^ui][^runtime]

## Manual cases

| ID | Steps | Pass condition on the updated build |
| --- | --- | --- |
| MAC-01 | Launch a test copy from Downloads or a translocated path. Inspect Settings. Quit and move it to Applications with Finder, then reopen. | The temporary launch shows move instructions and hides Request access. The installed launch no longer displays the location warning.[^runtime][^html][^ui] |
| MAC-02 | With access denied and live mode paused, click Check Permissions. Then enable live mode and wait at least four seconds. | The check alone neither prompts nor enables observation. The switch stays checked while waiting. No selections, model requests or repeated system prompts occur.[^tests][^ui][^ax] |
| MAC-03 | Use Request access and grant the installed copy in System Settings. Close Glance settings. Select the Python line in TextEdit, wait for completion, then select the port conflict. | Within the next permission checks the card resumes without a second toggle. Both excerpts and their distinct replies appear in order. Live mode stays on.[^guide][^fixture][^ui] |
| MAC-04 | While waiting, switch off before granting access. Repeat with Hide. Return to the card and select text. | Late approval does not restart either cancelled session. Enabling manually after approval works.[^tests][^ui] |
| MAC-05 | If an enabled system entry still yields denial, record both states. Refresh only the test app entry with the copy in Applications, reopen and repeat MAC-03. | Guidance explains removal and re-addition. Both selections work after recovery. If the mismatch cannot be reproduced, record that limitation.[^incident][^guide] |

## Evidence

Capture the status before focus changes, the status after each selection and the request count. The original incident demonstrated two replies after a manual refresh. Automatic recovery on a newly installed candidate requires its own run. The simulated-host tests cover the waiting and cancellation logic.[^incident][^tests]

[^preview]: [Preview selection and error handling](https://github.com/kpratihast/glance/blob/cbe56351661f45395fff38cc4937bc5f207aeb4bf8d999a3fffcbf63ec7fa478/desktop/src/main.ts)
[^incident]: Observed permission failure and recovery.
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^runtime]: [Tauri commands and request lifecycle](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs)
[^html]: [Card controls and settings](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/index.html)
[^tests]: [UI regression tests with a simulated host](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs)
[^ax]: [macOS Accessibility bridge](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^fixture]: [Synthetic first-use passages](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt)
