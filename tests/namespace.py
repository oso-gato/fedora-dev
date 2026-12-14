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
