#!/usr/bin/env bash
# Run inside Fedora Dev, after codex-box setup. No sign-in or model calls.
set -euo pipefail
test "$(id -u)" = 1000
test "$(podman info --format '{{.Host.Security.Rootless}}')" = true
if command -v codex; then echo 'Codex leaked into the Dev base' >&2; exit 1; fi
test ! -S /run/podman/podman.sock
for path in /tmp /var/tmp; do test -w "$path"; test -k "$path"; done
read -r slot _ < "$HOME/.codex-box/current"
case $slot in codex-box|codex-box-next) ;; *) exit 1 ;; esac
timeout 180 codex-box --version </dev/null
# shellcheck disable=SC2016 # Expand inside Distrobox.
distrobox enter --no-tty "$slot" -- bash -ec '
    test -s /run/codex-box-dev.md
    test ! -w /run/codex-box-dev.md
    test -w /tmp
    test -k /tmp
    test -w /checks/in
    test -r /checks/out
    test ! -w /checks/out
    command -v host-check
    test "$(host-check selinux)" = Enforcing
    test "$(host-check podman)" = true
    codex --version
    src=$(mktemp -d)
    job=smoke-${src##*.}
    cleanup() { build-tree finish "$job"; rm -rf -- "$src"; }
    trap cleanup EXIT
    git init -q "$src"
    build-tree run "$job" "$src" -- touch /build/marker
    build-tree run "$job" "$src" -- test -f /build/marker
' </dev/null
echo 'Nested codex-box, live host checks and reusable build tree passed'
