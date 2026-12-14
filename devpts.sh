# Sourced only by the nested Distrobox's pre-init hook. crun's private /dev
# already links ptmx into the new devpts instance. SELinux denies mounting the
# device over itself. Leave every other mount, including devpts setup, intact.
# shellcheck shell=sh
mount() {
    if [ "$#" -eq 3 ] && [ "$1" = --bind ] && [ "$2" = /dev/pts/ptmx ] &&
        [ "$3" = /dev/ptmx ] && [ -c /dev/ptmx ] && [ /dev/ptmx -ef /dev/pts/ptmx ]; then
        return 0
    fi
    command mount "$@"
}
