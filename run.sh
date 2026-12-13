#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
(( EUID != 0 )) || { echo 'Run as the bootstrap operator.' >&2; exit 1; }
state=$HOME/.codex-box
if [[ ! -d $state/in || ! -d $state/out ]] || ! systemctl --user is-active --quiet codex-box-checks.service; then
    echo 'Run fedora-bootstrap setup and check codex-box-checks.service first.' >&2
    exit 1
fi
if ! podman container exists fedora-dev; then
    podman build -t localhost/fedora-dev -f Containerfile .
    install -d -m700 "$state/dev"
    podman run -d --name fedora-dev --userns=keep-id:uid=1000,gid=1000 \
        -v "$state/dev:/home/dev:Z" -v "$state/in:/checks/in:Z" \
        -v "$state/out:/checks/out:ro,Z" localhost/fedora-dev
else
    podman start fedora-dev >/dev/null
fi
podman exec fedora-dev mkdir -p /home/dev/work
podman cp DEV.md fedora-dev:/home/dev/work/AGENTS.md
if [[ ${1:-} == shell ]]; then shift; set -- bash "$@"; else set -- codex "$@"; fi
exec podman exec -it -w /home/dev/work fedora-dev "$@"
