---
type: Test Plan
title: "Installation and release checks"
description: "Verify the downloaded package on each target before testing the first explanation."
tags: [release, installation, smoke]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:39:11Z" }
sources:
  - id: release
    resource: "https://github.com/kpratihast/glance/releases/tag/v0.1.0-preview.1"
    title: "Glance Desktop preview release"
  - id: readme
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md"
    title: "Installation guide and preview downloads"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: ci
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/.github/workflows/desktop.yml"
    title: "Desktop packaging workflow"
  - id: native
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs"
    title: "Native selection adapters"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: config
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/tauri.conf.json"
    title: "Window and package configuration"
---

Run these cases on clean test profiles with the actual [release artifacts](../decisions/distribution.md). Record the tag or commit, artifact name and digest, OS version, CPU, and whether Glance was previously installed. Use synthetic passages and a test provider. Keep the published preview and current source as separate runs.[^release][^readme][^guide]

## Manual cases

| ID | Steps | Pass condition |
| --- | --- | --- |
| INST-01 | On Intel and Apple Silicon Macs running macOS 14 or newer, extract the universal ZIP, move the app into Applications and open it. Record any trust warning separately from selection access. | After normal launch approval the card opens from Applications. Run [macOS access](macos-access.md) and confirm two consecutive selections.[^readme][^ci] |
| INST-02 | Install the x64 Windows package on a clean machine. Exercise WebView2 setup if absent. Open Glance and select the port error in a text editor exposing TextPattern. | The card renders and receives the selected passage. A build alone provides no evidence of UI Automation capture.[^guide][^native][^readme] |
| INST-03 | On Ubuntu 24.04, repeat on amd64 and arm64. Install the matching local package with APT, launch it and run [browser pairing](optional-features.md). | Dependencies resolve, the UI opens, native live capture is hidden and an explicit web selection reaches the card.[^ci][^guide][^ui] |
| INST-04 | Start with saved preferences, quit, install the candidate over the older version and reopen. Inspect settings and repeat the supported capture path. | Saved provider and appearance choices remain usable. Record any renewed OS prompt and verify recovery before calling the upgrade successful.[^ui][^guide] |

## Evidence

Attach the installer log, launch outcome, selected fixture, response and live switch state to each platform result. Report missing hardware as blocked and an unsupported capture path as not applicable. The [shared client](../decisions/desktop-runtime.md) still requires these platform checks.[^config][^guide]

[^release]: [Glance Desktop preview release](https://github.com/kpratihast/glance/releases/tag/v0.1.0-preview.1)
[^readme]: [Installation guide and preview downloads](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md)
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^ci]: [Desktop packaging workflow](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/.github/workflows/desktop.yml)
[^native]: [Native selection adapters](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/src/selection.rs)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^config]: [Window and package configuration](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src-tauri/tauri.conf.json)
