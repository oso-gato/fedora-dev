# Fedora Dev

Fedora Dev is a rootless Podman container on a [bootstrapped VPS](https://github.com/oso-gato/fedora-bootstrap).
Inside it, the `dev` user runs a private rootless Podman engine and a Distrobox
named `codex-box`. Only that inner box installs the development Codex CLI.
The VPS has its own independent `codex-box` for administration and checks.
Neither the VPS socket nor the host agent’s home is mounted in Dev.

## Start

Use the bootstrap operator account on Fedora 44 with enforcing SELinux,
`/dev/fuse` and 65,536 subordinate UIDs and GIDs. Install the current
bootstrap first. The launcher copies its installed agent recipe into a
small temporary build context. There is only one recipe to maintain.

```sh
./run.sh login --device-auth
./run.sh
./run.sh session editor        # name this conversation
./run.sh sessions              # names, UUIDs and state
./run.sh terminal tools        # persistent ordinary Dev shell
./run.sh shell                 # direct outer Fedora Dev shell
```

The first launch builds Fedora Dev and the inner box. It checks rootless
Podman, a sandboxed build and the permissions of both check mounts before
starting Codex. Inspect `podman logs fedora-dev` and run `podman exec fedora-dev
podman info` for nesting problems. Keep SELinux enforcing. Do not give Dev
privileged mode or the VPS socket to work around a missing feature.

The outer root filesystem is read-only. The launcher derives a private
seccomp profile from the host's Podman profile, allowing `setns` and
`sethostname` in the nested engine. Its non-root user still needs kernel
permission in the target namespace. The filter marks file handles unsupported
so nested Podman uses process start times during exec cleanup. It keeps the
restriction on reopening handles. Dev leaves its own `/proc` paths
unmasked so nested containers can mount a private process filesystem.
It shares neither the VPS process namespace nor the host network.
Use this environment only for trusted development. Run build commands in
the isolated build runner. The agent gets its own device namespace. The
Distrobox pre-init hook skips the redundant terminal bind only when the
private PTY devices already resolve to the same character device.

The mapped user owns a persistent
home in `~/.codex-box/dev` on the VPS. It holds repositories, checkpoints,
agent sign-in and the inner engine store. Keep this directory private.
The host timer checks both boxes hourly. Once per UTC day it attempts
to switch each idle box to a tested release. Connected views and active
turns defer the switch. Every registered conversation is restored by its
own UUID before the new image is selected. Use `./run.sh refresh` to
request an update. To register an older chat use
`./run.sh adopt NAME UUID [JOB]`.

Use `./run.sh session editor desktop` for a new named conversation in
the existing `~/work/desktop` project in Dev. From another device use
`./run.sh session editor`. Only the terminal UI needs reconnecting. No
Mosh or tmux is involved in Codex. The optional `terminal` command uses
one host-side tmux session with a single active client. See
[session behavior](https://github.com/oso-gato/fedora-bootstrap/blob/main/SESSIONS.md).

## Develop and validate

The launcher installs [the development instructions](DEV.md) in
`~/work/AGENTS.md`. In the outer shell, clone the target once under
`~/work/JOB`. From the inner agent use the same
[build tree](https://github.com/oso-gato/fedora-bootstrap/blob/main/build-tree.md)
across iterations. Validate locally first. Example for a committed checkout
named `desktop` that needs to know the real host’s SELinux state

```sh
id=$(host-check submit desktop 1 selinux 'Check the real kernel policy' \
    --expect 'Enforcing' --next 'Record the policy before the isolated pod test')
host-check status desktop
host-check wait "$id" 60       # optional
```

The host service runs the named check. For custom tests, open
`codex-box session reviews` on the host once to enable notifications.
Dev verifies the returned request hash, active attempt, clean checkout
and exact revision before queueing a continuation in the submitting
conversation. Results requested from a shell land in `job-desktop` for
this example. A continuation can use your Dev Codex allowance. The
terminal can close. Use `host-check status` in Dev or `codex-box checks`
on the VPS to see delivery progress. The service retries while Dev is down.
See [handoff and recovery](https://github.com/oso-gato/fedora-bootstrap/blob/main/CHECKS.md)
for synchronous probes, custom review, image identity and retry.

## Replace the outer container

Stop work and back up the home and any earlier container-local changes
before migration. Stop and rename the old `fedora-dev` container, then run
`./run.sh`. The new launcher requires the `nested-v2` label and the current Bootstrap
recipe. It refuses a v1 or unlabelled container. Keep a
separate backup of the home before reusing it. Never run two containers
against the same home. The inner image refresh is independent of this step.

## Product charter

[Functional requirements](design/REQUIREMENTS.md) ·
[Architecture](design/ARCHITECTURE.md) ·
[Technical requirements](design/TECHNICAL.md) ·
[Development plan](design/PLAN.md)

## Smoke test

From this checkout on the VPS, run
`podman exec fedora-dev bash -c "$(cat tests/smoke.sh)"` after setup.
Look for the final line `Nested codex-box, live host checks and reusable build tree passed`.
It checks the nested engine, executable placement, queue permissions,
real host SELinux and rootless Podman replies, and build-tree reuse. It
requires the check service and calls no model. Run `python3 tests/namespace.py`
for the offline filter and PTY tests.

[Bootstrap and Dev test results](https://github.com/oso-gato/fedora-bootstrap/blob/main/VALIDATION.md)
cover replacement, unattended delivery, follow-up tool calls and SSH resizing.
