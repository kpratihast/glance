# Glance Desktop test plans

These plans target source revision `a747d2d`. When checking a packaged release, record the actual build first. The [published preview](../decisions/distribution.md) predates automatic permission recovery.

## Suggested run order

For a quick smoke test, run the installation case for the target platform. On macOS include MAC-03. On Windows and macOS run CAP-01 and CAP-03, then CARD-02 and CARD-03. On Ubuntu use OPT-04 for the first selection. For a release candidate, complete all applicable cases, including negative tests with synthetic data.

## Plans

* [Installation and release checks](installation.md) - Verify the downloaded package on each target before testing the first explanation.
* [Live selection and exclusion checks](capture.md) - Test automatic capture, explicit shortcuts, duplicate suppression and protected inputs.
* [macOS permission regression](macos-access.md) - Reproduce the stale-grant incident and test waiting, cancellation and recovery on the installed build.
* [Card and conversation checks](card-chat.md) - Test persistent display, detail regeneration, follow-up context and replacement by a new selection.
* [Provider and streaming checks](provider-streaming.md) - Verify endpoint isolation, prompt boundaries, cancellation and incomplete replies using controlled responses.
* [Optional tools and browser pairing](optional-features.md) - Exercise each opt-in switch, browser delivery rules, comparison context and local Obsidian recall.

## Automated baseline

Run from the project root after [installing the build dependencies](https://github.com/kpratihast/glance/blob/a747d2d64ec70f1deb33045c90e3a6b75d98c2965e355102d05a5aa38611f918/README.md#build-from-source).

```sh
npm --prefix desktop test
cargo test --locked --manifest-path desktop/src-tauri/Cargo.toml
```

On 2026-12-10, 11 UI tests and 10 Rust tests passed locally. The optional live-provider test was skipped. See [provider setup](provider-streaming.md) for its command. The manual and controlled integration cases below have no recorded results for this run.

## Record a run

Copy the table into a run report. Include the build, date, OS and architecture, app or browser version, provider type and any pre-existing grants. Use Pass, Fail, Blocked or Not applicable. Give a reason for the last two. Record the exact failed step and attach redacted evidence. Exclude API keys, pairing codes and private selections.

| Case ID | Build and platform | Result | Observed behavior | Evidence or issue |
| --- | --- | --- | --- | --- |
| | | | | |

Count a case as passed only when all expected outcomes are observed. Report any failed, blocked or untested cases separately from the automated baseline.
