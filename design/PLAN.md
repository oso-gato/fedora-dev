# Development plan

Build the smallest complete loop first. Expand the test catalog only when a real product needs another capability.

| Order | Work | Proof |
|---|---|---|
| 1 | Agree on one product journey, its exact candidate identity and the exchange in [T1](TECHNICAL.md#t1-keep-one-small-exchange). Identify local and host-only assertions. | A failing fixture and a passing fixture have unambiguous expected results. |
| 2A | Dev worker implements checkpoint, submit, wait and resume. Use a fake host while 2B proceeds. | A pending job survives a closed terminal and resumes exactly once from a matching answer. |
| 2B | Host worker implements pickup, claim, bounded execution and reply. Use a fixed probe first. | An unsolicited command cannot run. A second delivery of the same request recovers the first outcome. |
| 2C | Environment worker prepares both agent boxes, isolated job runners, scoped caches, storage budgets and cleanup. | Attempts to write installed code fail. Ten build iterations fetch unchanged inputs once. A separate clean output build agrees. |
| 2D | Exercise independent Codex servers and clients. Repeat the same check before and after a slot switch. | A turn survives SSH loss. Each role restores two UUIDs, a new client redraws and the result appears once. |
| 3 | Integrate 2A–2D on a disposable Fedora target. Exercise the named host probe and nested Dev follow-up turn. | With nobody at either terminal, a failing named check returns evidence, Dev repairs it and a different candidate passes. |
| 4 | Exercise the product on the actual authorized target. A fresh reviewer checks the integrated candidate, tests and evidence. | The owner journey works. An old result cannot complete a new revision. Failures return to the responsible builder. |
| 5 | Deliver the verified artifact or perform the authorized deployment, then repeat the destination smoke test. | A usable product survives removal of both build trees. Record launch instructions, version, evidence and rollback path. |

## How the agents work

The Dev coordinator maintains a dependency list and the acceptance checks. Fan out only tasks with independent writes. Give each builder a private worktree, output directory and bounded resources. A test author can prepare failing cases alongside implementation. Serialize changes to shared interfaces, integration, operations on the same host resource and publication. Review the combined revision independently. There is no fixed number of agents and no owner checkpoint between routine iterations.

For every failure, record an observation, a hypothesis, the change and the next check. Retest locally before asking the host again. A blocked check leaves the job resumable and reports exactly what is missing. Never convert exhausted capacity, an expired request or a blocked check into success.

## Recovery tests

- Restart each runner before publication, after claim and after the check but before delivery. Verify a single result and no leaked process, port or fixture.
- Send a malformed request, a symlink, a duplicate ID with different bytes, a stale success and an unavailable target. None may advance the active candidate.
- Cross the cleanup threshold while another job is active. Expire a lease, supersede a job and promote a release. Check uncommitted edits, other jobs and published artifacts survive.
- Compare protected system paths and package inventories before and after builds. Confirm both job runners lack access to the administrator's home and host socket.
- On the CPU desktop, authenticate from a browser, observe the Omarchy shell, type a unique value in a terminal and read it back. Repeat after a restart. Record separately which tests were run on a substitute target.
