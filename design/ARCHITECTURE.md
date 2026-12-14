# Development and host validation

## One owner for each operation

| Component | Responsibility | Boundary |
|---|---|---|
| Dev `codex-box` | Understand the product, plan work, coordinate builders and reviewers, consume results, deliver | Distrobox inside Fedora Dev using a private rootless engine. Never mount the VPS engine socket. |
| Host `codex-box` | Manage the VPS for the owner and interpret host-only checks | Use host-owned probes and inspect custom requests in the inbox. Interactive administration rights never transfer to requests. |
| Existing host check service | Pick up requests, enforce allowed operations, run isolated targets and publish observations | Only named, host-owned tests with typed arguments. No command string supplied by Dev. |
| Dev job runner | Wake a waiting job, restore its checkpoint and launch the next Codex turn | One writer per job. A session can end without losing the work. |

Distrobox packages tools and integrates them with their parent. It shares paths and supports host commands. **It cannot enforce isolation on its own.** Run offline builds under Bubblewrap with read-only inputs. Use separate disposable Podman targets for container integration. If nested rootless Podman is unsupported, report the missing capability before installing a second agent. Never make the Dev container privileged to make nesting work.

## What happens while nobody is watching

1. Dev records the acceptance checks, task dependencies and candidate in durable project storage. It finishes local checks first. Each independent task has its own worktree and output directory.
2. Dev saves a pending request and the continuation point together, then publishes one request file by atomic rename into `~/.codex-box/in`. The exact artifact travels separately by digest. The queue carries references and observations.
3. The host service checks the inbox at startup and during normal operation. It privately claims each request. Fixed probes run unattended. Only the probe determines the result.
4. Custom work stays in the host inbox for independent review. The service queues its ID in the registered host `reviews` conversation. It can receive work without an attached terminal. Run any builds in a separate host build tree. A test needing kernel changes or reboot requires a disposable VM. Return the limitation when the target is unavailable.
5. The service publishes the response atomically in `~/.codex-box/out`. Dev mounts replies read-only. The existing deployed desktop can be checked by exact image ID. Testing a new desktop candidate requires a separate authorized target.
6. The Dev runner wakes, verifies identity and records the result before notifying the original Codex thread. Its UUID stays local to Dev. A shell submission creates a project conversation. The result queues behind any active turn. A failure leads to diagnosis, repair, local retest and a new candidate. A pass advances the plan. A blocker names the missing capability and leaves independent tasks runnable. Repeated identical failures prompt a new hypothesis or a specific blocker, never an unattended retry loop.

## Where packages and builds live

Keep the operating system small. Install only enduring platform functions on the host, such as SELinux, networking, Podman and Distrobox. Keep the Dev base focused on running jobs. A long-lived tool with its own runtime, update cadence or dependency conflicts gets a versioned, replaceable tool box, following the `codex-box` pattern. Related tools can share one image. Project libraries go into the job's dependency root. A library does not need its own container.

Build new tool versions in an isolated image build, smoke-test them, then select the new image for new jobs. Active jobs retain their original digest. Keep the prior image while in use or needed for rollback. Store credentials and durable state outside the image. Expose only the named entrypoint. Do not inject tool directories into the parent system PATH.

Each job has durable edits, checkpoints and results plus a separate disposable tree on each side. Reuse the same compatible tree throughout a build. For final clean verification, use a fresh output directory with the same verified inputs. Production runs a published artifact and never depends on a temporary tree.
