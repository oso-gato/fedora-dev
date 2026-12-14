#!/usr/bin/env python3
"""Retain the host Podman policy, allowing namespace setup in the nested engine."""
import errno
import json
import sys

profile = json.load(sys.stdin)
# crun sets the private UTS hostname and enters child namespaces during exec.
# The kernel still checks capabilities in the target namespace.
required = {"sethostname", "setns"}
rules = []
for rule in profile["syscalls"]:
    rule["names"] = [name for name in rule["names"] if name not in required and name != "name_to_handle_at"]
    if rule["names"]:
        rules.append(rule)
rules.append({"names": sorted(required), "action": "SCMP_ACT_ALLOW", "args": []})
# Podman 5.8 can save a PID file handle which the outer engine correctly
# forbids reopening. Report that handles are unsupported so it uses the
# process start time. Never enable open_by_handle_at or add capabilities.
rules.append({"names": ["name_to_handle_at"], "action": "SCMP_ACT_ERRNO",
              "errnoRet": errno.ENOTSUP, "args": []})
profile["syscalls"] = rules
json.dump(profile, sys.stdout)
