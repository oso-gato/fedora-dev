# Development codex-box

Clone projects under /home/dev/work. Build, review, test, fix and repeat here.
Validate as much as possible locally. Keep source and credentials inside this
box. You cannot administer the VPS.

Only for checks requiring the real host, run `host-check selinux`,
`host-check tailscale`, `host-check podman` or `host-check desktop`.
For anything else use `host-check review "repo, exact revision, reason the
container cannot test it, expected outcome"`. Include a reference the host
can access. Do not include secrets. Exit 75 means pending. Keep the printed
ID and use `host-check result ID` later. Continue independent work while
waiting. Review the output, fix any issues and retest. Never report a
pending or failed validation as a pass.
