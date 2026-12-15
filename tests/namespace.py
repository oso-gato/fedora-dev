#!/usr/bin/env python3
"""Check both nested adaptations without changing the machine or mounting anything."""
import errno
import json
from pathlib import Path
import subprocess
import tempfile
import os

source = Path(__file__).resolve().parents[1]
original = {"defaultAction": "SCMP_ACT_ERRNO", "syscalls": [
    {"names": ["read", "write", "name_to_handle_at"], "action": "SCMP_ACT_ALLOW"},
    {"names": ["setns", "sethostname", "open_by_handle_at"], "action": "SCMP_ACT_ALLOW",
     "includes": {"caps": ["CAP_SYS_ADMIN"]}},
    {"names": ["open_by_handle_at"], "action": "SCMP_ACT_ERRNO", "errnoRet": errno.EPERM}
]}
modified = json.loads(subprocess.check_output(
    ["python3", source / "nested-seccomp.py"], input=json.dumps(original).encode()))
rules = modified.pop("syscalls")
assert modified == {"defaultAction": "SCMP_ACT_ERRNO"}
assert rules[:3] == [
    dict(original["syscalls"][0], names=["read", "write"]),
    dict(original["syscalls"][1], names=["open_by_handle_at"]),
    original["syscalls"][2]]
assert rules[3:] == [
    {"names": ["sethostname", "setns"], "action": "SCMP_ACT_ALLOW", "args": []},
    {"names": ["name_to_handle_at"], "action": "SCMP_ACT_ERRNO", "errnoRet": errno.ENOTSUP, "args": []}]

with tempfile.TemporaryDirectory() as directory:
    mock = Path(directory) / "mount"
    mock.write_text('#!/bin/sh\necho "$*"\n')
    mock.chmod(0o700)
    cmd = """. ./devpts.sh
mount -t devpts devpts /dev/pts
mount --bind /dev/pts/ptmx /dev/ptmx
mount --bind /dev/pts/ptmx /dev/console
mount --bind /etc/hosts /dev/ptmx
"""
    lines = subprocess.check_output(["/bin/sh", "-ec", cmd], text=True, cwd=source,
                                    env=dict(os.environ, PATH=directory)).splitlines()
    expected = cmd.splitlines()[1:]
    if Path("/dev/ptmx").samefile("/dev/pts/ptmx"):
        del expected[1]
    assert lines == [line[6:] for line in expected], lines
print("PASS nested seccomp scope and PTY bind selection")

# Exercise the actual build step with no capability tools on PATH.
recipe = (source / "Containerfile").read_text()
step = recipe[recipe.index("caps=$(rpm"):recipe.index("    done &&")] + "done\n"
mock_helpers = r"""
rpm() { test "$1" = -q && test "$4" = shadow-utils && printf '%s\n' "$RPM_CAPS"; }
setcap() { echo "$*"; recorded=$1; }
getcap() { if test "$RETAIN" = yes; then echo "$1 $recorded"; fi; }
"""
with tempfile.TemporaryDirectory() as directory:
    Path(directory, "grep").symlink_to("/usr/bin/grep")
    uid = "/usr/bin/newuidmap cap_setuid=ep"
    gid = "/usr/bin/newgidmap cap_setgid=ep"
    spec = uid + "\n" + gid + "\n/usr/bin/unrelated cap_chown=ep"
    for caps, retain, success in ((spec, "yes", True), (uid, "yes", False),
                                  (spec.replace("setuid", "chown"), "yes", False),
                                  (spec, "no", False)):
        result = subprocess.run(["/bin/sh", "-ec", mock_helpers + step], text=True,
                                env=dict(PATH=directory, RPM_CAPS=caps, RETAIN=retain),
                                capture_output=True)
        assert (result.returncode == 0) == success, result
        if success:
            assert result.stdout.splitlines() == ["cap_setuid=ep /usr/bin/newuidmap",
                                                  "cap_setgid=ep /usr/bin/newgidmap"]
print("PASS exact RPM capability metadata and read-back for both mapping helpers")
