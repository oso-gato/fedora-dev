#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
(( EUID != 0 )) || { echo 'Run as the bootstrap operator.' >&2; exit 1; }
state=$HOME/.codex-box
if [[ ! -d $state/in || ! -d $state/out ]] || ! systemctl --user is-active --quiet codex-box-checks.service; then
    echo 'Run fedora-bootstrap setup and check codex-box-checks.service first.' >&2
    exit 1
fi
build() (
    # Send only these inputs to Podman. Both roles use the same installed recipe.
    context=$(mktemp -d)
    trap 'rm -rf -- "$context"' EXIT
    mkdir "$context/shared"
    cp Containerfile DEV.md host-check devpts.sh containers.conf storage.conf .dockerignore "$context/"
    cp /usr/local/bin/codex-box /usr/local/libexec/codex-box-build \
       /usr/local/share/codex-box/{build-tree,Containerfile,install-codex.sh,sessions.py} "$context/shared/"
    podman build --force-rm -t localhost/fedora-dev "$context"
)
if ! podman container exists fedora-dev; then
    build
    install -d -m700 "$state/dev"
    # Allow crun to enter its own namespaces. Keep the rest of Fedora's filter.
    policy=$(podman info --format '{{json .Host.Security}}' | python3 -c 'import json, sys; print(json.load(sys.stdin)["seccompProfilePath"])')
    python3 nested-seccomp.py < "$policy" > "$state/dev-seccomp.json"
    podman run -d --name fedora-dev --userns=keep-id:uid=1000,gid=1000 \
        --user dev --read-only --device /dev/fuse --security-opt label=type:container_engine_t \
        --security-opt "seccomp=$state/dev-seccomp.json" --security-opt 'unmask=/proc/*' \
        --tmpfs /run/user/1000:rw,mode=0700,U \
        -v "$state/dev:/home/dev:Z" -v "$state/in:/checks/in:Z" \
        -v "$state/out:/checks/out:ro,Z" localhost/fedora-dev
else
    if [[ $(podman inspect --format '{{ index .Config.Labels "io.codex-box.dev" }}' fedora-dev) != nested-v2 ]]; then
        echo 'Back up any earlier Dev container and follow the migration notes before starting.' >&2
        exit 1
    fi
    podman start fedora-dev >/dev/null
fi
podman exec fedora-dev sh -ec '
    test "$(id -u)" = 1000
    test ! -w /usr && test ! -S /run/podman/podman.sock
    mkdir -p "$HOME/work"
    install -m644 /usr/local/share/codex-box/DEV.md "$HOME/work/AGENTS.md"
    test "$(podman info --format "{{.Host.Security.Rootless}}")" = true
    codex-box setup
'
if [[ ${1:-} == terminal ]]; then shift; exec codex-box dev-terminal "$@"; fi
tty=()
if [[ -t 0 && -t 1 ]]; then tty=(-it); fi
if [[ ${1:-} == shell ]]; then shift; set -- bash "$@"; else set -- codex-box "$@"; fi
exec podman exec "${tty[@]}" -w /home/dev/work fedora-dev "$@"
