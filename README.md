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
./run.sh shell                 # outer Fedora Dev shell
```

The first launch builds Fedora Dev and the inner box. It checks rootless
Podman, a sandboxed build and the permissions of both check mounts before
starting Codex. Inspect `podman logs fedora-dev` and run `podman exec fedora-dev
podman info` for nesting problems. Keep SELinux enforcing. Do not give Dev
privileged mode or the VPS socket to work around a missing feature.

The outer root filesystem is read-only. The launcher derives a private
seccomp profile from the host's Podman profile, allowing `setns` and
`sethostname` in the nested engine. Its non-root user still needs kernel
permission in the target namespace. Dev leaves its own `/proc` paths
unmasked so nested containers can mount a private process filesystem.
It shares neither the VPS process namespace nor the host network.
Use this environment only for trusted development. Run build commands in
the isolated build runner.

The mapped user owns a persistent
home in `~/.codex-box/dev` on the VPS. It holds repositories, checkpoints,
agent sign-in and the inner engine store. Keep this directory private.
The host timer checks both boxes hourly, stages one update per UTC day and
defers active sessions. The next bare interactive launch after a refresh
resumes the last session in the same directory. Use `./run.sh resume` to
choose another session. Use `./run.sh refresh` to request an immediate update.

## Develop and validate

The launcher installs [the development instructions](DEV.md) in
`~/work/AGENTS.md`. In the outer shell, clone the target once under
`~/work/JOB`. From the inner agent use the same
[build tree](https://github.com/oso-gato/fedora-bootstrap/blob/main/build-tree.md)
across iterations. Validate locally first. Example for a committed checkout
named `desktop` that needs to know the real host’s SELinux state

```sh
host-check submit desktop 1 selinux 'Require enforcing before testing the image. Record the result in the plan.'
```

The host service runs the named check, returns its observations and starts
a bounded `codex-box exec` turn on that exact Dev revision. This can use
your Dev Codex allowance. The terminal can close. Keep the container running.
See [handoff and recovery](https://github.com/oso-gato/fedora-bootstrap/blob/main/CHECKS.md)
for synchronous probes, custom review, image identity and retry.

## Replace the outer container

Stop work and back up the home and any earlier container-local changes
before migration. Stop and rename the old `fedora-dev` container, then run
`./run.sh`. The launcher refuses earlier unlabelled containers. Keep a
separate backup of the home before reusing it. Never run two containers
against the same home. The inner image refresh is independent of this step.

## Product charter

[Functional requirements](design/REQUIREMENTS.md) ·
[Architecture](design/ARCHITECTURE.md) ·
[Technical requirements](design/TECHNICAL.md) ·
[Development plan](design/PLAN.md)

## Smoke test

From this checkout on the VPS, run
`podman exec -i fedora-dev bash < tests/smoke.sh` after setup.
It checks the nested engine, executable placement, queue permissions,
and build-tree reuse without calling a model.
