---
type: Design Decision
title: "macOS permission recovery"
description: "Check the running app’s effective access and preserve the user’s intent while waiting for a grant."
tags: [macos, permissions, onboarding]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: incident
    resource: "Glance development chat, GitHub preview installation and two TextEdit selections after refreshing macOS access"
    title: "Observed permission failure and recovery"
  - id: preview
    resource: "https://github.com/kpratihast/glance/blob/cbe56351661f45395fff38cc4937bc5f207aeb4bf8d999a3fffcbf63ec7fa478/desktop/src/main.ts"
    title: "Preview selection and error handling"
  - id: ax
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m"
    title: "macOS Accessibility bridge"
  - id: runtime
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs"
    title: "Tauri commands and request lifecycle"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: html
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/index.html"
    title: "Card controls and settings"
  - id: tests
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs"
    title: "UI regression tests with a simulated host"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: fixture
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt"
    title: "Synthetic first-use passages"
---

During preview testing, System Settings showed Glance enabled while the running app reported denied access. Moving the app into Applications alone did not resolve it. Refreshing the grant for the installed copy restored two successive TextEdit explanations. That test established a recovery path without proving why the earlier entry failed.[^incident]

## Why the first check was misleading

The [downloaded preview](distribution.md) skipped the read when Glance was frontmost. Its status could show Watching until focus changed. A denied read then cleared the switch. The current source checks effective trust independently, using `AXIsProcessTrusted()` before starting observation.[^preview][^ax][^runtime][^ui]

## State transitions on main

| Situation | Behavior |
| --- | --- |
| Launch from Downloads or an AppTranslocation path | Explain how to move the app with Finder and reopen it. Hide the access request button at the temporary location.[^runtime][^ui][^html] |
| Open Settings or choose **Check Permissions** | Inspect the current grant without prompting or starting a paused session. **Request access** is a separate explicit action.[^ui][^ax][^tests] |
| Enable live mode without a grant | Show **Waiting for permission** and retain the checked switch. Recheck every two seconds without reading selections or repeatedly prompting.[^ui][^tests] |
| Grant arrives | Resume when live mode is still requested. Automatic selection reads wait until Settings is closed and Glance loses focus.[^ui][^tests] |
| User cancels or hides the card | Cancel observation and invalidate pending checks. A late grant cannot restart the cancelled session.[^ui][^tests] |

## Recovery and acceptance

Quit Glance and move it into Applications. In **System Settings → Privacy & Security**, open **Device Control and Data Access** or **Accessibility**. If an enabled entry still fails, remove it and add the copy in Applications. Reopen Glance and enable [live highlights](../requirements/live-highlights.md). Select the Python error and then the port error in TextEdit. Confirm two distinct replies and a switch that remains on.[^guide][^incident][^fixture]

The two-selection test used the preview after manual recovery. Simulated-host tests cover the newer retry behavior. A fresh-install test of that new flow remains separate.[^incident][^tests]

[^incident]: Observed permission failure and recovery.
[^preview]: [Preview selection and error handling](https://github.com/kpratihast/glance/blob/cbe56351661f45395fff38cc4937bc5f207aeb4bf8d999a3fffcbf63ec7fa478/desktop/src/main.ts)
[^ax]: [macOS Accessibility bridge](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.m)
[^runtime]: [Tauri commands and request lifecycle](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/main.rs)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^html]: [Card controls and settings](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/index.html)
[^tests]: [UI regression tests with a simulated host](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^fixture]: [Synthetic first-use passages](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/fixtures/first-use.txt)
