#!/usr/bin/env bash
# Exercise the host launcher's lifecycle without a Podman store or systemd.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export root HOME=$root/home PATH=$root/bin:$PATH
state=$HOME/.codex-box
unit=$HOME/.config/systemd/user/fedora-dev-restore.service
mkdir -p "$state"/{in,out} "$root"/{bin,libexec,share/codex-box,repo,store}
chmod 500 "$state/out"
cp Containerfile DEV.md host-check devpts.sh containers.conf storage.conf .dockerignore nested-seccomp.py "$root/repo/"
sed -e "s|/usr/local/|$root/|g" -e 's|/dev/fuse|/dev/null|g' run.sh > "$root/repo/run.sh"
mkdir "$root/repo/tests"
cp tests/smoke.sh "$root/repo/tests/"
cd "$root/repo"
chmod +x run.sh
touch "$root"/libexec/codex-box-build "$root"/share/codex-box/{build-tree,Containerfile,install-codex.sh,sessions.py}
echo '{"defaultAction":"SCMP_ACT_ERRNO","syscalls":[]}' > "$root/profile"
echo '0 1000 1
1 100000 65536' > "$root/map"
touch not-a-build-input
cat > "$root/bin/mock" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
cd "$root/store"
echo "${0##*/} $1 ${2:-}" >> "$root/events"
case ${0##*/} in
  systemctl)
    case $2 in
      is-active) [[ ! -e $root/offline ]] ;;
      daemon-reload) [[ ! -e $root/unit-error ]] ;;
    esac
    exit ;;
  codex-box)
    printf '%s\n' "$*" >> "$root/commands"
    [[ ! -e $root/no-ready ]] || exit 44
    if [[ $* == 'setup --refresh' ]]; then
        slot=codex-box
        if [[ -e $HOME/.codex-box/current ]] && grep -q '^codex-box ' "$HOME/.codex-box/current"; then slot=codex-box-next; fi
        echo "$slot 2026-12-16 2" > "$HOME/.codex-box/current"
    fi
    exit ;;
  id) echo 1000; exit ;;
esac
[[ ! -e /proc/$$/fd/8 && ! -e /proc/$$/fd/9 ]]
case "$1" in
  container)
    if [[ $2 == exists ]]; then test -e "$3"; exit; fi
    target=${!#}
    case "$4" in
      '{{.ID}}') cat "$target" ;;
      '{{.Image}}') cat "$target/recipe" ;;
      *io.codex-box.dev*) echo "${LABEL:-nested-v2}" ;;
      *io.codex-box.inputs*) cat "$target/recipe" ;;
      *State.Running*) if [[ -f $target/up ]]; then echo true; else echo false; fi ;;
      *ExecIDs*) echo "${EXECS:-0}" ;;
      *Mounts*)
        printf '[{"Source":"%s/dev","Destination":"/home/dev","RW":true},{"Source":"%s/in","Destination":"/checks/in","RW":true},{"Source":"%s/out","Destination":"/checks/out","RW":%s}]' \
            "${MOUNT_HOME:-$HOME}/.codex-box" "$HOME/.codex-box" "$HOME/.codex-box" "${WRITABLE:-false}" ;;
      *) exit 22 ;;
    esac ;;
  info)
    if [[ $3 == *Rootless* ]]; then echo true; else
        printf '{"rootless":true,"seccompProfilePath":"%s/profile"}\n' "$root"
    fi ;;
  unshare) awk "$3" "$root/map" "$root/gid-map" ;;
  build)
    [[ ! -f $root/build-error && $3 == --label && $5 == --iidfile ]]
    src=${!#}
    [[ -s $src/host-check && -f $src/shared/sessions.py && ! -f $src/not-a-build-input ]]
    grep -Fxq 'ENTRYPOINT ["/usr/libexec/catatonit/catatonit", "--"]' "$src/Containerfile"
    [[ $(find "$src" -type f | wc -l) -eq 13 ]]
    echo "${4#*=}" > "$6"
    if [[ -e $root/busy-during-build ]]; then touch "$root/busy"; fi
    cp "$src/DEV.md" "$root/$(cat "$6").md" ;;
  image)
    if [[ $2 == inspect ]]; then echo "${!#} ${TAGS:-0}"; else
        [[ $2 == rm && $3 == --no-prune ]]
        echo "$4" >> "$root/retired"
    fi ;;
  create)
    [[ ! -e fedora-dev-staging && ! -f $root/create-error && $2 == --pull=never && $4 == fedora-dev-staging && $* != *" --init "* ]]
    [[ $* == *'--userns=keep-id:uid=1000,gid=1000 --user dev --read-only'* && $* != *--privileged* ]]
    [[ $* == *'--tmpfs /tmp:rw,mode=1777 --tmpfs /var/tmp:rw,mode=1777'* ]]
    [[ $* == *'/checks/out:ro,Z'* && $* == *'/home/dev:Z'* && $* != *podman.sock* ]]
    uuid=$(od -An -N32 -tx1 /dev/urandom | tr -d ' \n')
    mkdir "$uuid"
    echo "${!#}" > "$uuid/recipe"
    echo "$uuid" | tee fedora-dev-staging ;;
  rename)
    if [[ $3 == fedora-dev && -f $root/rename-error ]]; then rm "$root/rename-error"; exit 1; fi
    mv "$(grep -lx "$2" fedora-dev* | head -n1)" "$3" ;;
  start)
    [[ ! -e /proc/$$/fd/9 ]]
    touch "$2/up"
    cp "$root/$(cat "$2/recipe").md" "$root/share/codex-box/DEV.md" ;;
  stop) rm "$2/up" ;;
  rm) test ! -e "$2/up"; rm "$(grep -lx "$2" fedora-dev* | head -n1)" ;;
  exec)
    [[ ! -e /proc/$$/fd/9 ]]
    if [[ ${3:-} == sh ]]; then
        [[ -e $2/up ]]
        cmd=${5//\/checks\//$HOME\/.codex-box\/}
        HOME=$HOME/.codex-box/dev sh -ec "$cmd" "${@:6}"
    elif [[ ${4:-} == ps ]]; then echo "${TASKS:-codex-box}"
    elif [[ ${4:-} == idle ]]; then [[ ! -e $root/busy ]] || exit 75
    else
        printf '%s\n' "$*" > "$root/exec"
        if [[ ${!#} == hold ]]; then
            touch "$root/holding"
            while [[ -e $root/holding ]]; do sleep .05; done
        fi
    fi ;;
  *) echo "Unexpected Podman call: $*" >&2; exit 1 ;;
esac
MOCK
chmod +x "$root/bin/mock"
for cmd in systemctl codex-box podman id; do ln -s mock "$root/bin/$cmd"; done
reject() { if "$@" >"$root/log" 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi; }
current() { cat "$root/store/fedora-dev"; }
echo '0 1000 1' > "$root/gid-map"
reject ./run.sh login
cp "$root/map" "$root/gid-map"
./run.sh login --device-auth
first=$(current)
pointer=$state/dev/.codex-box/current
grep -qx 'codex-box 2026-12-16 2' "$pointer"
grep -q "$first codex-box login --device-auth" "$root/exec"
grep -q "podman exec $first codex-box restore" "$unit"
cmp DEV.md "$state/dev/work/AGENTS.md"
# Podman and its monitor must live beyond the startup unit's cgroup.
test "$(grep -c '^ExecStart=/usr/bin/systemd-run --user --scope --quiet ' "$unit")" = 2
if grep -q '^StandardOutput=null' "$unit"; then exit 1; fi
# Simulate the two commands inside the scopes after a cold boot.
rm "$root/store/$first/up"
while read -r -a args; do "${args[@]}"; done < <(
    sed -n -e 's|^ExecStart=/usr/bin/systemd-run --user --scope --quiet ||; t boot' -e 'b' -e ':boot' -e "s|%h|$HOME|g; s|/usr/bin/podman|$root/bin/podman|; p" "$unit"
)
[[ -f $root/store/$first/up ]]
grep -q "$first codex-box restore" "$root/exec"
./run.sh smoke
grep -q 'host-check selinux' "$root/exec"
echo durable > "$state/dev/session"
./run.sh session editor desktop
[[ $(grep -c '^podman build ' "$root/events") == 1 ]]
grep -q "$first codex-box session editor desktop" "$root/exec"
touch "$root/offline"
./run.sh shell
grep -q "$first bash" "$root/exec"
rm "$root/offline"
reject env LABEL=other ./run.sh
reject env WRITABLE=true ./run.sh
ln -s "$HOME" "$root/alias"
MOUNT_HOME="$root/alias" ./run.sh shell
reject env MOUNT_HOME="$root/other" ./run.sh shell
echo 'PASS first boot, verified mounts and offline reconnection'

echo change >> DEV.md
./run.sh shell hold &
pid=$!
for _ in {1..120}; do if [[ -e $root/holding ]]; then break; fi; sleep .05; done
test -e "$root/holding"
flock -sn "$state/dev-launch.lock" true
reject ./run.sh upgrade
rm "$root/holding"
wait "$pid"
reject env EXECS=1 ./run.sh upgrade
reject env TASKS=integration ./run.sh upgrade
touch "$root/busy-during-build"
reject ./run.sh upgrade
rm "$root/busy-during-build" "$root/busy"
[[ $(current) == "$first" && -e $root/store/$first/up ]]
for failure in busy build-error create-error unit-error no-ready rename-error; do
    touch "$root/$failure"
    reject ./run.sh upgrade
    if [[ -e $root/$failure ]]; then rm "$root/$failure"; fi
    [[ $(current) == "$first" && -e $root/store/$first/up && ! -e $root/store/fedora-dev-previous && ! -e $root/store/fedora-dev-staging ]]
    grep -qx 'codex-box 2026-12-16 2' "$pointer"
    grep -q "podman start $first" "$unit"
done
echo 'PASS parallel checks, attached shell, active turn and upgrade rollback'
./run.sh upgrade
second=$(current)
[[ $second != "$first" ]]
grep -qx 'codex-box-next 2026-12-16 2' "$pointer"
grep -qx "$(cat "$root/store/$first/recipe")" "$root/retired"
grep -qx 'setup --refresh' "$root/commands"
grep -q "podman start $second" "$unit"
cmp DEV.md "$state/dev/work/AGENTS.md"
./run.sh upgrade
[[ $(current) == "$second" ]]
echo 'operator edits' > "$state/dev/work/AGENTS.md"
echo change >> "$root/share/codex-box/sessions.py"
before=$(wc -l < "$root/retired")
TAGS=1 ./run.sh upgrade
[[ $(wc -l < "$root/retired") == "$before" ]]
[[ $(current) != "$second" && $(cat "$state/dev/session") == durable ]]
grep -qx 'operator edits' "$state/dev/work/AGENTS.md"
echo 'PASS changed instructions and shared recipe, same-day refresh, private data preserved'
legacy=$(current)
: > "$root/store/$legacy/recipe"
reject ./run.sh upgrade
grep -q 'legacy' "$root/log"
rm "$root/store/$legacy/up"
./run.sh upgrade
[[ $(current) != "$legacy" ]]
touch "$root/store/fedora-dev-staging"
reject ./run.sh
grep -q 'Interrupted upgrade' "$root/log"
echo 'PASS stopped legacy migration and interrupted-switch detection'
