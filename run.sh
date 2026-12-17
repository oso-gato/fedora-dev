#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
fail() { echo "$1" >&2; exit 1; }
(( EUID != 0 )) || fail 'Run as the bootstrap operator.'
# CoreOS supplies these JSON helpers in a rootless tools image.
if [[ -x /usr/local/libexec/codex-coreos/python3 ]]; then
    export PATH="/usr/local/libexec/codex-coreos:$PATH"
fi
state=$HOME/.codex-box
unit=$HOME/.config/systemd/user/fedora-dev-restore.service
upgrade=false
if [[ ${1:-} == upgrade ]]; then
    (( $# == 1 )) || fail 'Usage: ./run.sh upgrade'
    upgrade=true
fi
[[ -d $state/in && -d $state/out ]] || fail 'Run fedora-bootstrap setup first.'
for path in "$state" "$state/in" "$state/out" "$state/dev"; do
    [[ ! -L $path ]] || fail "Refusing a redirected Dev mount: $path"
done
# Serialize startup, then keep a shared lease while a shell is attached.
# Host delivery and daily refresh take the same shared lease.
exec 8>"$state/dev-start.lock" 9>"$state/dev-launch.lock"
flock -x 8
flock -s 9
# Even an inspection can start rootless helpers that outlive this process.
podman_query() { podman "$@" 8>&- 9>&-; }
if podman_query container exists fedora-dev-previous || podman_query container exists fedora-dev-staging; then
    fail 'Interrupted upgrade. Check the recovery instructions before starting Dev.'
fi
id='' previous=''
if podman_query container exists fedora-dev; then
    id=$(podman_query container inspect --format '{{.ID}}' fedora-dev)
    [[ $id =~ ^[a-f0-9]{64}$ ]] || fail 'Missing Dev container ID.'
    [[ $(podman_query container inspect --format '{{ index .Config.Labels "io.codex-box.dev" }}' "$id") == nested-v2 ]] ||
        fail 'Back up the older Dev container and follow the migration notes first.'
    podman_query container inspect --format '{{json .Mounts}}' "$id" | python3 -c '
import json, sys
from pathlib import Path
root = Path(sys.argv[1])
mounts = {m["Destination"]: (m["Source"], m["RW"]) for m in json.load(sys.stdin)}
for src, dst, rw in [("dev","/home/dev",True), ("in","/checks/in",True), ("out","/checks/out",False)]:
    # Fedora may report the operator home as /home or /var/home. Allow
    # that alias only above the protected .codex-box directory.
    source, writable = mounts.get(dst, ("", None))
    path = Path(source)
    if (writable != rw or path.parts[-2:] != (root.name, src)
            or path.parent.parent.resolve() != root.parent.resolve()):
        sys.exit("Dev has an unexpected mount at " + dst + ". Back up the existing home first.")' "$state"
    previous=$(podman_query container inspect --format '{{ index .Config.Labels "io.codex-box.inputs" }}' "$id")
elif (( $? != 1 )); then
    fail 'Cannot query rootless Podman.'
fi
if [[ -z $id ]] || $upgrade; then
    flock -xn 9 || fail 'Dev is busy. Close its shells and retry after the active operation.'
fi
if ! systemctl --user is-active --quiet codex-box-checks.service; then
    [[ -n $id && $upgrade == false ]] || fail 'Start codex-box-checks.service before installation.'
    echo 'Host checks are offline. Restore codex-box-checks.service for delivery.' >&2
fi

# Keep the build context small and identify exactly the installed inputs.
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
context=$tmp/context
mkdir -p "$context/shared"
inputs=(Containerfile DEV.md host-check devpts.sh containers.conf storage.conf .dockerignore)
cp "${inputs[@]}" "$context/"
cp /usr/local/bin/codex-box /usr/local/libexec/codex-box-build \
   /usr/local/share/codex-box/{build-tree,Containerfile,install-codex.sh,sessions.py} "$context/shared/"
policy=$(podman_query info --format '{{json .Host.Security}}' | python3 -c '
import json, sys
security = json.load(sys.stdin)
if not security["rootless"] or not security.get("seccompProfilePath"):
    sys.exit("Dev needs rootless Podman and its seccomp profile.")
print(security["seccompProfilePath"])')
python3 nested-seccomp.py < "$policy" > "$tmp/filter"
recipe=$({ sha256sum run.sh; (cd "$context"; export LC_ALL=C; sha256sum ../filter "${inputs[@]}" shared/*); } | sha256sum | cut -d' ' -f1)

ready() {
    # Keep user-authored instructions. Refresh only a previous managed copy.
    podman exec "$1" sh -ec '
        test "$(id -u)" = 1000
        test ! -w /usr
        test ! -S /run/podman/podman.sock
        for path in /tmp /var/tmp; do test -w "$path"; test -k "$path"; done
        test -w /checks/in
        test -r /checks/out
        test ! -w /checks/out
        test "$(podman info --format "{{.Host.Security.Rootless}}")" = true
        mkdir -p "$HOME/work" "$HOME/.codex-box"
        cd "$HOME/work"
        codex-box setup "$@"
        default=$HOME/.codex-box/dev-default.md
        source=/usr/local/share/codex-box/DEV.md
        if test ! -L AGENTS.md && { test ! -e AGENTS.md || cmp -s "$default" AGENTS.md; }; then
            install -C -m644 "$source" AGENTS.md
        fi
        install -C -m644 "$source" "$default"
    ' sh "${@:2}"
}

# Reopen this exact container after a VPS reboot without executing a checkout.
restore_unit() {
    mkdir -p "${unit%/*}"
    if [[ -f $unit ]]; then cp "$unit" "$tmp/saved-unit"; fi
    cat > "$tmp/unit" <<UNIT
# Managed by Fedora Dev
[Unit]
Description=Restore Fedora Dev and its saved conversations
Wants=codex-box-checks.service
After=codex-box-checks.service
[Service]
Type=oneshot
ExecStart=/usr/bin/systemd-run --user --scope --quiet /usr/bin/flock -os %h/.codex-box/dev-launch.lock /usr/bin/podman start $1
ExecStart=/usr/bin/systemd-run --user --scope --quiet /usr/bin/flock -os %h/.codex-box/dev-launch.lock /usr/bin/podman exec $1 codex-box restore
TimeoutStartSec=30min
[Install]
WantedBy=default.target
UNIT
    install -m644 "$tmp/unit" "$unit"
    systemctl --user daemon-reload
    if [[ ! -f $tmp/saved-unit ]]; then systemctl --user enable fedora-dev-restore.service; fi
}

# Never prune another image, a user tag or a layer shared with another build.
retire_image() {
    local meta
    meta=$(podman image inspect --format '{{ index .Labels "io.codex-box.inputs" }} {{len .RepoTags}}' "$1" 2>/dev/null) || return 0
    if [[ $meta == "$2 0" ]]; then podman image rm --no-prune "$1" >/dev/null || true; fi
}

replace() (
    exec 8>&- 9>&-
    # Keep the existing container intact until its replacement is operational.
    old=$id
    if [[ -L $unit ]] || { [[ -e $unit ]] && ! grep -qx '# Managed by Fedora Dev' "$unit"; }; then
        fail 'A custom fedora-dev-restore.service already exists. Keep it separate.'
    fi
    [[ -c /dev/fuse && -r /dev/fuse && -w /dev/fuse ]] || fail 'Dev needs read and write access to /dev/fuse.'
    podman unshare awk '
        { n=65537-$1; if (n>0) mapped[FILENAME] += ($3<n ? $3 : n) }
        END { exit(mapped[ARGV[1]]!=65537 || mapped[ARGV[2]]!=65537) }
    ' /proc/self/uid_map /proc/self/gid_map || fail 'Dev needs 65536 subordinate UIDs and GIDs.'
    running=false
    if [[ -n $old ]]; then
        old_image=$(podman container inspect --format '{{.Image}}' "$old")
        running=$(podman container inspect --format '{{.State.Running}}' "$old")
        [[ $running == false || $running == true ]] || fail 'Unable to identify the Dev state.'
    fi
    require_idle() {
        local tasks
        [[ $previous =~ ^[0-9a-f]{64}$ ]] || fail 'For the first upgrade, finish all work and stop the legacy Dev container manually.'
        [[ $(podman container inspect --format '{{len .ExecIDs}}' "$old") == 0 ]] || fail 'Dev has active commands.'
        tasks=$(podman exec "$old" podman ps --format '{{.Names}}')
        if grep -qEv '^(codex-box(-next)?)?$' <<< "$tasks"; then fail 'Dev still has running test containers.'; fi
        podman exec "$old" codex-box idle || fail 'Could not confirm an idle Dev agent. Upgrade deferred.'
    }
    if $running; then require_idle; fi
    podman build --force-rm --label "io.codex-box.inputs=$recipe" --iidfile "$tmp/image" "$context"
    image=$(cat "$tmp/image")
    install -d -m700 "$state/dev"
    profile=$state/dev-seccomp-$recipe.json
    install -m600 "$tmp/filter" "$profile"
    candidate='' renamed=false stopped=false saved=false prior=''
    # shellcheck disable=SC2329 # Called by the EXIT trap.
    rollback() {
        echo 'Dev readiness failed. Restoring the previous selection.' >&2
        if [[ -f $tmp/unit ]]; then
            if [[ -f $tmp/saved-unit ]]; then
                install -m644 "$tmp/saved-unit" "$unit"
            else
                systemctl --user disable fedora-dev-restore.service || true
                rm -f -- "$unit"
            fi
            systemctl --user daemon-reload || true
        fi
        if [[ $candidate =~ ^[a-f0-9]{64}$ ]]; then
            if [[ $(podman container inspect --format '{{.State.Running}}' "$candidate") == true ]]; then
                # A later rename or systemd error can follow a successful
                # inner switch. Restore the pointer inside Dev before leaving.
                if $saved; then
                    podman exec "$candidate" sh -ec '
                        cd "$HOME/.codex-box"
                        if test -n "$1"; then
                            temp=$(mktemp ./rollback.XXXXXX)
                            printf "%s\n" "$1" > "$temp"
                            mv -fT "$temp" current
                        else
                            rm -f -- current
                        fi
                    ' sh "$prior" || return 1
                fi
                podman stop "$candidate" >/dev/null || return 1
            fi
            podman rm "$candidate" >/dev/null || return 1
        fi
        rm -f -- "$profile"
        if $renamed; then podman rename "$old" fedora-dev || return 1; fi
        if $stopped; then
            podman start "$old" >/dev/null && podman exec "$old" codex-box restore ||
                echo 'Check the previous Dev container before retrying.' >&2
        fi
        retire_image "$image" "$recipe"
    }
    trap rollback EXIT
    if $running; then
        require_idle
        podman stop "$old" >/dev/null
        stopped=true
    fi
    # Podman's implicit read-only-root tmpfs can come back as 1755 on
    # restart. Dev and its inner Distrobox both need writable sticky temp.
    candidate=$(podman create --pull=never --name fedora-dev-staging --userns=keep-id:uid=1000,gid=1000 \
        --user dev --read-only --device /dev/fuse --security-opt label=type:container_engine_t \
        --security-opt "seccomp=$profile" --security-opt 'unmask=/proc/*' \
        --tmpfs /run/user/1000:rw,mode=0700,U \
        --tmpfs /tmp:rw,mode=1777 --tmpfs /var/tmp:rw,mode=1777 \
        -v "$state/dev:/home/dev:Z" -v "$state/in:/checks/in:Z" \
        -v "$state/out:/checks/out:ro,Z" "$image")
    [[ $candidate =~ ^[a-f0-9]{64}$ ]] || fail 'Missing candidate ID.'
    podman start "$candidate" >/dev/null
    prior=$(podman exec "$candidate" sh -ec '
        mkdir -p "$HOME/.codex-box"
        cd "$HOME/.codex-box"
        test ! -L current
        if test -e current; then test -f current && head -c 128 current; fi
    ')
    [[ -z $prior || $prior =~ ^codex-box(-next)?\ [0-9]{4}-[0-9]{2}-[0-9]{2}(\ [0-9]+)?$ ]] ||
        fail 'Check the Dev agent selection before upgrading.'
    saved=true
    # Hold results until a fresh inner slot has restored the saved conversations.
    ready "$candidate" --refresh
    if [[ -n $old ]]; then
        podman rename "$old" fedora-dev-previous
        renamed=true
    fi
    podman rename "$candidate" fedora-dev
    restore_unit "$candidate"
    trap - EXIT
    if [[ -n $old ]]; then
        podman rm "$old" >/dev/null
        if [[ $previous =~ ^[0-9a-f]{64}$ ]]; then
            rm -f -- "$state/dev-seccomp-$previous.json"
            retire_image "$old_image" "$previous"
        fi
    fi
    printf '%s\n' "$candidate" > "$tmp/id"
)

if [[ -z $id ]] || { $upgrade && [[ $recipe != "$previous" ]]; }; then
    replace
    read -r id < "$tmp/id"
    flock -s 9
else
    if [[ $recipe != "$previous" ]]; then
        echo 'Dev inputs changed. Run ./run.sh upgrade when idle.' >&2
    fi
    podman start "$id" 8>&- 9>&- >/dev/null
    ready "$id" 8>&- 9>&-
fi
exec 8>&-
rm -rf -- "$tmp"
trap - EXIT
if $upgrade; then echo "Fedora Dev ready: $id"; exit 0; fi
if [[ ${1:-} == smoke ]]; then podman exec "$id" bash -c "$(cat tests/smoke.sh)" 9>&-; exit; fi
if [[ ${1:-} == terminal ]]; then shift; codex-box dev-terminal "$@" 9>&-; exit; fi
tty=()
if [[ -t 0 && -t 1 ]]; then tty=(-it); fi
if [[ ${1:-} == shell ]]; then shift; set -- bash "$@"; else set -- codex-box "$@"; fi
podman exec "${tty[@]}" -w /home/dev/work "$id" "$@" 9>&-
