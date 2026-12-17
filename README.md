# Fedora Dev

Fedora Dev is a rootless Podman container on a [bootstrapped VPS](https://github.com/oso-gato/fedora-bootstrap).
Inside it, the `dev` user runs a private rootless Podman engine and a Distrobox
named `codex-box`. Only that inner box installs the development Codex CLI.
The VPS has its own independent `codex-box` for administration and checks.
Neither the VPS socket nor the host agent’s home is mounted in Dev.

## Start

Complete [Fedora Bootstrap](https://github.com/oso-gato/fedora-bootstrap#readme)
first. Connect to the VPS as its operator (normally `core`). Run the
commands below in the **VPS SSH shell** without sudo. If the host agent
is open, use another SSH session.
Dev needs enforcing SELinux, rootless Podman, `/dev/fuse`, 65,536 subordinate
UIDs and GIDs, and the current installed Bootstrap recipe. The host and Dev
use separate Codex sign-ins.

On [Fedora CoreOS](https://github.com/oso-gato/fedora-bootstrap#install-fedora-coreos),
wait for `sudo systemctl start codex-firstboot.service` to succeed.
Run `systemctl --user is-active codex-box-checks.service` as `core`.
The launcher uses Bootstrap's rootless tools image for JSON processing.
Keep the host deployment unchanged. Dev still has its own engine, Python
and Distrobox inside the outer container.

Clone once on the host. If you already have the sources, enter the
`fedora-dev` directory and start with `./run.sh smoke`. Substitute your
checkout's path for `~/fedora-dev` in later commands.

```sh
git clone --branch main https://github.com/oso-gato/fedora-dev.git ~/fedora-dev &&
  cd ~/fedora-dev &&
  ./run.sh smoke
```

The first launch builds Dev and its nested agent. The smoke test checks
the real host's SELinux and Podman responses without calling a model.
Look for `Nested codex-box, live host checks and reusable build tree passed`.
After that passes, sign in to Dev with the browser. This login is separate
from the host login. Then open the main Dev conversation.

```sh
cd ~/fedora-dev && ./run.sh login --device-auth && ./run.sh
```

### Open a project and enable handoff

For custom validation, sign in to the host agent and run
`codex-box session reviews` once from the VPS shell. You may disconnect
from the reviewer after it opens. Routine checks work without this step.

For example, run the following in a VPS shell to work on Fedora Desktop.
The launcher clones the source once **inside Dev** at `/home/dev/work/desktop`
and opens the `editor` conversation in the nested `codex-box`. The job
name is `desktop`. This does not install the desktop on the VPS.

```sh
cd ~/fedora-dev &&
  ./run.sh shell -c 'git clone --branch main https://github.com/oso-gato/fedora-desktop.git desktop' &&
  ./run.sh session editor desktop
```

From another device, reconnect with `~/fedora-dev/run.sh session editor`.
The project and conversation stay on the server. From `~/fedora-dev`,
use `./run.sh sessions` to list names,
UUIDs and state. `./run.sh shell` starts an ordinary outer shell. For a
persistent shell use `./run.sh terminal tools`. That optional command uses
one host-side tmux session. Codex needs only SSH.
See [session behavior](https://github.com/oso-gato/fedora-bootstrap/blob/main/SESSIONS.md).

## What stays on the host

The outer root filesystem is read-only. Dev uses Fedora's packaged
`catatonit` inside the image so the init process can run under the
SELinux `container_engine_t` domain. The launcher derives a private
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

## Develop and validate

The launcher installs [the development instructions](DEV.md) in
`~/work/AGENTS.md` and preserves your edits on upgrade. Each project session
also receives a read-only copy of the role instructions, even when a Git root
excludes the parent file. Keep one checkout per job in `~/work/JOB`.
From the inner agent use the same
[build tree](https://github.com/oso-gato/fedora-bootstrap/blob/main/build-tree.md)
across iterations. Validate locally first. Example for a committed checkout
named `desktop` that needs to know the real host’s SELinux state. Ask the
`editor` agent to run these commands to keep the reply in that conversation.
To try the same example manually, open a Dev shell with
`~/fedora-dev/run.sh shell` on the host. Run the block only once per job.
Submitting a job can start a new Dev turn without an SSH session.

```sh
id=$(host-check submit desktop 1 selinux 'Check the real kernel policy' \
    --expect 'Enforcing' --next 'Record the policy before the isolated pod test') &&
  host-check status desktop &&
  host-check wait "$id" 60
```

Waiting is optional. A timeout leaves the request active. For a custom
test, continue with the
[Desktop trial request](https://github.com/oso-gato/fedora-desktop#request-a-host-only-test-from-dev)
as attempt 2 after confirming the first result and completing the local tests.
Dev verifies the returned request hash, active attempt, clean checkout
and exact revision before queueing a continuation in the submitting
conversation. Results requested from a shell land in `job-desktop` for
this example. Each job has one active attempt. Increment the number after a fix
and keep the checkout clean. A later attempt supersedes an earlier review.
Use `host-check status desktop` in Dev or `codex-box checks desktop` on the VPS to
follow this job. The host can also look up one request by ID. Its default
view keeps pending requests visible alongside the 20 latest receipts.
A queued turn can consume Codex usage. A pass advances the plan,
a failure triggers a new build and a blocker records the missing capability.
The host retries while Dev is down.
See [handoff and recovery](https://github.com/oso-gato/fedora-bootstrap/blob/main/CHECKS.md)
for synchronous probes, custom review, image identity and retry.

The [four-attempt lab test](https://github.com/oso-gato/fedora-bootstrap/blob/main/VALIDATION.md)
follows one project from an incorrect build through two corrections,
host acceptance and a saved release. It uses two real boxes with local
scripted responses. The lab also checks interrupted delivery, a cold
restart and saved receipts. A [parallel test](https://github.com/oso-gato/fedora-bootstrap/blob/main/VALIDATION.md#four-projects-with-one-reviewer)
checks that one project can finish while three reviews are pending.
The smoke test at the top of this guide
checks installation without starting a conversation.

## Reboot and recovery

On first installation the launcher enables `fedora-dev-restore.service` in
the Bootstrap operator's user manager. After a reboot it starts the exact
container by ID and reopens registered conversations without waiting for
an agent download. Open programs and
unsent drafts end on reboot. No old shell command or prompt is replayed.
The service exits after startup. To check its last run use

```sh
journalctl --user -b -u fedora-dev-restore.service --no-pager
podman logs fedora-dev
./run.sh sessions
```

If the check service is down, the existing Dev shell can still open.
On the host run `systemctl --user restart codex-box-checks.service` to
restore handoffs. To opt out of boot startup use `systemctl --user disable
fedora-dev-restore.service`. Open a stopped container with the launcher.
For nesting problems run `podman exec fedora-dev podman info`. Keep SELinux
enforcing, Dev unprivileged and the host socket outside Dev.

## Update Dev

`./run.sh refresh` updates just the inner agent. After updating Bootstrap or
pulling a changed Dev recipe, the launcher warns when the outer container
has older inputs. It keeps using the current container until you upgrade.
Back up the Dev home, finish pending work and exit ordinary Dev shells,
including detached tmux shells. In the host checkout run

```sh
git pull --ff-only
./run.sh upgrade
./run.sh smoke
```

An upgrade checks for attached clients, detached turns and running test
containers before and after building. If busy, it leaves the current
container running. Delivery waits while the launcher replaces the outer
container. The candidate must restore a fresh inner agent with the saved
conversations before it takes the `fedora-dev` name. A failed switch
attempts to restore the previous container, inner agent selection and
boot unit. The same home is
used throughout. Container rollback cannot undo edits to that home.

**First migration.** A previous `nested-v2` container without an input
digest lacks the idle check. Once work has stopped, run
`podman stop fedora-dev` before `./run.sh upgrade`. For a v1 or unlabelled
container, back up its home and any container-local files and give the
stopped container a distinct name before installing Dev.

**Interrupted switch.** If a power loss leaves `fedora-dev-staging` or
`fedora-dev-previous`, the launcher pauses to protect the shared home.
Inspect `podman ps -a --no-trunc` and the ID in
`systemctl --user cat fedora-dev-restore.service`. Stop work first.
Keep the container identified by the last successful boot unit. Rename any
other stopped containers to unused backup names before restoring the selected
one to `fedora-dev` and running `./run.sh smoke`. If interrupted on the first
install with no unit, set aside the stopped staging container and rerun the
launcher. Never run two containers against the same Dev home.

## Product charter

[Functional requirements](design/REQUIREMENTS.md) ·
[Architecture](design/ARCHITECTURE.md) ·
[Technical requirements](design/TECHNICAL.md) ·
[Development plan](design/PLAN.md)

## Verification

Run `bash tests/launcher.sh` and `python3 tests/namespace.py` as a regular
Linux user for offline checks. The launcher test uses stand-ins for Podman
and systemd. It covers installation, restart commands, stale inputs,
upgrade deferral, rollback, shell leases and persistent data. The namespace
test covers seccomp and PTY setup. Use `./run.sh smoke` for the live checks.

[Bootstrap and Dev test results](https://github.com/oso-gato/fedora-bootstrap/blob/main/VALIDATION.md)
cover replacement, unattended delivery, follow-up tool calls and SSH resizing.
