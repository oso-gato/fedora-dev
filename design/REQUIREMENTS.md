# What the two agents must deliver

Dev owns the outcome from brief to usable product. The host owns the VPS. A host check should feel like running a local test that takes longer. Neither agent should need the owner to copy a request, reopen a terminal or interpret a log.

This design uses the [dev-pair charter](https://github.com/oso-gato/dev-pair/tree/f2e829b0bcaa1fb5d22cf9b12261a122a607d25c) as an example. It covers one Fedora VPS and one development environment. It adds no ticket, pull request or human approval step to individual tests.

## Functional requirements

| ID | Outcome | Observable acceptance |
|---|---|---|
| F1 | Follow the target repository | Dev reads the current charter and repository instructions, identifies the baseline revision, defines the outcome and writes measurable acceptance checks. Missing documents need only a short job brief. |
| F2 | Design, build, validate, iterate | Dev assigns independent tasks concurrently, integrates changes, runs unit, integration and user-journey tests, then repairs and retests failures. A fresh reviewer examines the exact candidate. |
| F3 | Escalate only what Dev cannot prove | A host request says why the local result is insufficient, identifies the candidate and check, and states what success looks like. Local work continues while it waits. |
| F4 | Pick up and return automatically | With both terminals closed, the host notices a request, performs a bounded test and sends evidence. Dev resumes the right job without a person relaying messages. |
| F5 | Keep the running systems clean | Installing tools, building, testing and cleaning up leave the deployed OS and application files of the host, Dev and both agent boxes unchanged. No project gets the host management credentials or engine socket. |
| F6 | Reuse then retire | Ten iterations of the same build fetch unchanged source and dependencies once. Completed, cancelled, superseded and promoted builds release their temporary resources. Crashes and storage pressure do not lose edits. |
| F7 | Deliver and verify | The owner receives the usable product, a launch or access path, check results and known limitations. Dev verifies the requested journey at the agreed destination. If deployment is outside scope, delivery ends at the agreed artifact. |
| F8 | Resume work across devices | Each role restores its named conversations on agent refresh. SSH reconnects at the current device size. Duplicate delivery must not replay accepted work. |

## Example acceptance test

For a CPU-only Omarchy desktop, Dev verifies the build and exercises browser login, actual desktop frames and keyboard input in an isolated test. If the remaining question is whether the real Fedora VPS can start the same candidate as a rootless user under enforcing SELinux, Dev requests that one check. The host reports the renderer and compositor state. Authentication and browser interaction require separate observations. Dev records the separate browser interaction test and cleanup evidence. An HTTP 200 with a black desktop fails. Missing target access is blocked. Neither outcome is a pass.

See [architecture](ARCHITECTURE.md), [technical requirements](TECHNICAL.md) and [delivery plan](PLAN.md).
