---
type: Design Decision
title: "GitHub preview distribution"
description: "Deliver native packages through GitHub and distinguish release artifacts from later source changes."
tags: [release, packaging]
generated: { by: "codex/gpt-6", at: "2026-12-10T05:31:49Z" }
sources:
  - id: release
    resource: "https://github.com/kpratihast/glance/releases/tag/v0.1.0-preview.1"
    title: "Glance Desktop preview release"
  - id: preview
    resource: "https://github.com/kpratihast/glance/blob/cbe56351661f45395fff38cc4937bc5f207aeb4bf8d999a3fffcbf63ec7fa478/desktop/src/main.ts"
    title: "Preview selection and error handling"
  - id: ui
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts"
    title: "Card state and selection polling"
  - id: ci
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/.github/workflows/desktop.yml"
    title: "Desktop packaging workflow"
  - id: readme
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md"
    title: "Installation guide and preview downloads"
  - id: incident
    resource: "Glance development chat, GitHub preview installation and two TextEdit selections after refreshing macOS access"
    title: "Observed permission failure and recovery"
  - id: guide
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md"
    title: "Desktop usage and platform verification"
  - id: scope
    resource: "Glance development chat, user request to improve onboarding without Developer ID signing"
    title: "Signing scope for this iteration"
  - id: ubuntu
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/scripts/setup-ubuntu.sh"
    title: "Ubuntu build prerequisites"
  - id: windows
    resource: "https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/scripts/setup-windows.ps1"
    title: "Windows build prerequisites"
---

The project distributes downloadable desktop packages through GitHub Releases. The published `v0.1.0-preview.1` and the documented source revision `a747d2d` have different [macOS onboarding behavior](macos-access.md). A source push alone does not replace the release assets.[^release][^preview][^ui][^ci]

## Platform coverage

| Target | Artifact | Verification boundary |
| --- | --- | --- |
| macOS 14+ | Universal ZIP for Intel and Apple Silicon | The workflow checks both architectures and the ad hoc signature. Manual preview recovery was exercised in TextEdit.[^readme][^ci][^incident] |
| Windows x64 | NSIS installer | The build produces an installer with WebView2 setup. Desktop selection still needs a Windows interaction test.[^readme][^guide] |
| Ubuntu 24.04 | Separate amd64 and arm64 Debian packages | APT resolves runtime dependencies. Package installation and linked libraries are checked. Web highlights use the extension.[^readme][^ci][^guide] |

## Release decisions

Developer ID signing and notarization were explicitly deferred. The macOS preview uses ad hoc signing and Windows uses an unsigned installer. Users may see operating-system trust warnings. macOS launch approval and permission to read selections are independent steps.[^scope][^readme][^incident]

The build workflow runs on manual dispatch or a change to its workflow file on main. It packages the extension alongside the client. Source builders can use the platform setup scripts for missing prerequisites. For release testing, install the downloaded artifact and exercise a real selection on each supported path.[^ci][^readme][^ubuntu][^windows][^guide]

[^release]: [Glance Desktop preview release](https://github.com/kpratihast/glance/releases/tag/v0.1.0-preview.1)
[^preview]: [Preview selection and error handling](https://github.com/kpratihast/glance/blob/cbe56351661f45395fff38cc4937bc5f207aeb4bf8d999a3fffcbf63ec7fa478/desktop/src/main.ts)
[^ui]: [Card state and selection polling](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/src/main.ts)
[^ci]: [Desktop packaging workflow](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/.github/workflows/desktop.yml)
[^readme]: [Installation guide and preview downloads](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md)
[^incident]: Observed permission failure and recovery.
[^guide]: [Desktop usage and platform verification](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/desktop/README.md)
[^scope]: Signing scope for this iteration.
[^ubuntu]: [Ubuntu build prerequisites](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/scripts/setup-ubuntu.sh)
[^windows]: [Windows build prerequisites](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/scripts/setup-windows.ps1)
