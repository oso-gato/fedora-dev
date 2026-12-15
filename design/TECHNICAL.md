# Technical requirements

## T1. Keep one small exchange

The [host service](https://github.com/oso-gato/fedora-bootstrap/blob/main/checks.py) and
[Dev client](../host-check) share two mounted directories. A v2 job request
uses this shape. The IDs below illustrate their formats.

```json
{
  "v": 2,
  "job": "desktop-42",
  "attempt": 3,
  "id": "a01d9dee37f5408c9aeb4f62bf38f98c",
  "commit": "0123456789abcdef0123456789abcdef01234567",
  "artifact": "",
  "check": "selinux",
  "target": "fedora-vps",
  "reason": "Dev cannot observe the VPS kernel policy.",
  "acceptance": "Enforcing",
  "reference": "Desktop acceptance plan, step 2",
  "next": "Record the policy before the isolated pod test."
}
```

The host accepts bounded regular files and dispatches fixed checks. For
`desktop` the artifact is the full local image ID. The probe pins the live
container ID, checks its image and runs its installed health check. Deliver
images separately. A desktop probe does not establish which source produced
the image. Preserve that mapping in the build record. Free text goes to
`review`. The host never accepts a caller-selected executable.

Responses echo the request and its SHA-256 plus expected and observed
results, start and finish times, and `pass`, `fail` or `blocked`. Keep browser
interaction as separate acceptance evidence. An unattended probe must never
reboot a server, install a package or deploy a candidate.

## T2. Resume safely

- Write a temporary file, flush, rename and sync the directory. The host
  polls every two seconds and stores its own claim before probing. Named
  probes are read-only and may repeat after interruption. Saved responses
  suppress duplicates. A pending review survives restarts.
- The worker writes progress receipts and retries unavailable destinations.
  A review notification carries a validated request ID to the host's
  registered `reviews` conversation. It cannot supply command arguments.
  A human operator can also inspect and answer the same inbox.
  The reviewer stages the first response in a separate writable directory.
  The service checks the request digest before publishing. A stale result
  or wait returns 3 even when the earlier attempt passed.
- Dev keeps the submitting thread ID in its private checkpoint. The worker
  pins the outer container by ID. Dev checks the request hash, latest
  attempt, repository HEAD and clean status under the submission lock.
  It enqueues the result in that conversation, or a named project
  conversation for shell submissions. A stable client message ID and a
  lookup of pending and recorded messages reconcile missing receipts.
  Verify current state again when the queued turn starts. A queue receipt
  is not evidence of completed development.
- Each inner Distrobox runs a private Codex app server. Detached turns
  continue when SSH disappears. On refresh, connected views and active
  turns defer replacement. A new slot resumes every registered thread by
  UUID before activation. It must preserve project scope and queue identity.
  The two boot services use the last verified slots. A missing project
  must be reported without blocking recovery of unrelated conversations.
  Standalone chats can be adopted by UUID. The optional host tmux server
  preserves interactive shells outside the agent refresh cycle.

## T3. Protect the live systems

Use a read-only Fedora Dev root. Run offline build commands through
[build-tree](https://github.com/oso-gato/fedora-bootstrap/blob/main/build-tree.md)
inside either Distrobox. Only a job lane and temporary filesystems are
writable in a build. Stage verified inputs first. Build additional toolchains
as disposable images with project dependencies locked privately.

Choose signed native packages, then a publisher’s signed package or
repository, then a pinned official release with a verified signature or
publisher checksum. A failed lookup must stop the build. See
[package sources](https://github.com/oso-gato/fedora-bootstrap/blob/main/PACKAGE-SOURCES.md).
A pinned community OCI image such as Webtop fixes its identity. It cannot
prove the provenance of every bundled package. Keep this exception separate
from the host and both agent images.

## T4. Reuse and retire

Maintain the checkout, user edits, checkpoints, evidence and releases outside
scratch. Key scratch by role, job and lane. Reuse compatible sources and
dependencies. Lease each writer and skip busy jobs during collection.
On completion, cancellation, supersession or promotion preserve results first,
then explicitly retire that job in each participating role.

Run collection on setup, hourly while available and at job boundaries. Allow
24 hours idle, seven days absolute age, 10 GiB per role and a 10% free block
and inode reserve. The worker measures aggregate use every two seconds and
at command exit. At the limit it stops the command and collects idle trees.
Writes can briefly overshoot between checks. Bootstrap configures no
filesystem quota. Podman layers, durable project data and evidence need
separate capacity planning.
