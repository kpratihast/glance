---
type: Test Plan
title: "Optional tools and browser pairing"
description: "Exercise each opt-in switch, browser delivery rules, comparison context and local Obsidian recall."
tags: [features, browser, obsidian]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:39:11Z" }
sources:
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: options
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/features.ts"
    title: "Feature defaults and suggested actions"
  - id: vault
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs"
    title: "Vault storage and related notes"
  - id: tests
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs"
    title: "UI regression tests with a simulated host"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: provider
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs"
    title: "Provider validation, prompts and stream tests"
  - id: browser
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/browser-extension/worker.js"
    title: "Browser context menu and encrypted delivery"
  - id: rules
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs"
    title: "App rules and browser listener"
---

Use a fresh profile, a disposable Obsidian vault containing `.obsidian`, a Chrome or Edge test profile and a synthetic HTTP or HTTPS page. Begin before pairing with all [productivity switches](../requirements/optional-features.md) off. Use a local provider and restore the starting configuration afterward.[^guide][^options][^vault]

## Manual cases

| ID | Steps | Pass condition |
| --- | --- | --- |
| OPT-01 | Change one switch, cancel and reopen. Save it, relaunch and check the others. Repeat independently for each switch with its required settings. | All five start off. Cancel discards edits and Save persists only the intended settings.[^tests][^options] |
| OPT-02 | Enable Suggested next action, highlight an error and click its suggestion once. Disable it and select another error. | One diagnostic follow-up appears in the thread. No suggestion remains when disabled.[^options][^ui] |
| OPT-03 | Pin a 30-second timeout, select a 45-second timeout, then compare. Inspect the request, disable comparison and re-enable it. | Both passages appear without unrelated chat. Disabling the feature clears the pin.[^tests][^provider] |
| OPT-04 | Enable browser capture and pair Chrome or Edge. Turn live mode off. Use Explain with Glance on a web selection. Repeat with browser rules Off and Shortcut only. | Explicit delivery works while live mode is paused. Off blocks it. Shortcut only accepts it. The provider receives the passage without the browser hostname as extra prompt context.[^browser][^rules][^provider] |
| OPT-05 | Disable browser capture, retry the menu, then re-enable with the previous code. Pair again with the new code. | The listener closes when disabled. The old code fails after re-enabling and the new pairing restores delivery.[^guide][^rules][^tests] |
| OPT-06 | Enable [vault recall](../decisions/vault.md). Highlight `EADDRINUSE port 3000`, verify no file yet, save an outcome, then select `EADDRINUSE port 8000` and save again. | The outcome appears on the related selection. The second Markdown note links to the first under Glance. Unrelated text gives no match in this isolated vault.[^vault][^tests] |
| OPT-07 | Disable recall and select a related passage. Inspect the card, files and provider payload. Try a path without `.obsidian` when re-enabling. | Related results disappear, saved notes remain and no outcome is injected into the model prompt. An invalid vault is rejected.[^vault][^ui][^provider] |

## Coverage

The automated tests exercise simulated browser events, paired payload validation, app modes, pins and temporary-vault matching. Run OPT-04 and OPT-05 in both browsers to verify the real menu and connection. Keep pairing codes and credentials out of the report.[^tests][^rules][^vault]

[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^options]: [Feature defaults and suggested actions](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/features.ts)
[^vault]: [Vault storage and related notes](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/vault.rs)
[^tests]: [UI regression tests with a simulated host](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/tests/features.test.mjs)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^provider]: [Provider validation, prompts and stream tests](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/provider.rs)
[^browser]: [Browser context menu and encrypted delivery](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/browser-extension/worker.js)
[^rules]: [App rules and browser listener](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/features.rs)
