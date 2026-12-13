# Fedora Dev

This Fedora 44 Podman container is the development codex-box. Codex runs
directly as the unprivileged `dev` user alongside Git, Python, Node and npm.
It has a separate login and workspace, no host engine socket and no exposed
ports. The old development system is on
[superseded](https://github.com/oso-gato/fedora-dev/tree/superseded).

## Run on the VPS

Complete [fedora-bootstrap](https://github.com/oso-gato/fedora-bootstrap)
first. As the same non-root operator, run these commands from this checkout.

```sh
./run.sh login --device-auth     # first run builds and starts the container
./run.sh shell                   # clone projects here, then exit
./run.sh                         # start Codex in /home/dev/work
```

Build, review, test, fix and repeat inside this box. Add project-specific
tools to the Containerfile as needed. The home directory, including projects
and Codex credentials, persists at `~/.codex-box/dev`. Keep it private.
Use `podman stop fedora-dev` to stop. The next invocation starts it again.
After changing the image recipe, stop and remove the container with
`podman rm fedora-dev` once stopped, then rerun the launcher.

## Check something only the host can see

Inside the dev shell or from Codex, use one of the following.

```sh
host-check selinux
host-check tailscale
host-check podman
host-check desktop
host-check review "Check the desktop on the VPS after the update. Confirm a terminal opens."
host-check result ID
```

The first four wait up to 30 seconds for the host service. A custom review
prints an ID for the host Codex session to pick up via its inbox. Include
the exact source revision and a reachable reference for code-specific
requests. No project files are copied to the host by this command.

Exit 75 means pending. Retry `host-check result ID` with the printed ID.
Otherwise the command returns the host output and exit status. Fix failures
in Dev, then submit a new check. Only the request directory is writable by
Dev. Replies are mounted read-only.
