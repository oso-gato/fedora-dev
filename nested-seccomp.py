#!/usr/bin/env python3
"""Retain the host Podman policy, allowing namespace setup in the nested engine."""
import json
import sys

profile = json.load(sys.stdin)
# crun sets the private UTS hostname and enters child namespaces during exec.
# The kernel still checks capabilities in the target namespace.
required = {"sethostname", "setns"}
rules = []
for rule in profile["syscalls"]:
    rule["names"] = [name for name in rule["names"] if name not in required]
    if rule["names"]:
        rules.append(rule)
rules.append({"names": sorted(required), "action": "SCMP_ACT_ALLOW", "args": []})
profile["syscalls"] = rules
json.dump(profile, sys.stdout)
