# Technical requirements

## T1. Keep one small exchange

The [host service](https://github.com/oso-gato/fedora-bootstrap/blob/main/checks.py) and
[Dev client](../host-check) share two mounted directories. A v1 job request
uses this shape. The IDs below illustrate their formats.

```json
{
  "v": 1,
  "job": "desktop-42",
  "attempt": 3,
  "id": "a01d9dee37f5408c9aeb4f62bf38f98c",
  "commit": "0123456789abcdef0123456789abcdef01234567",
  "artifact": "",
  "check": "selinux",
  "target": "fedora-vps",
  "reason": "The real VPS must be enforcing before the desktop can be accepted. Record the result."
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
- The delivery worker retries a stopped Dev container. Dev checks the
  request hash, latest attempt, repository HEAD and clean status. A per-job
  lock and durable turn marker prevent duplicate launches. When an
  interrupted turn is ambiguous, inspect its log before explicit retry.
- Resume with a bounded Codex turn in the nested Dev box using the plan and
  evidence. Treat log text as data. After changing the candidate, repeat the
  affected checks with a new attempt. Store job state outside build trees.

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
and inode reserve. The worker checks aggregate use every two seconds. A hard
ceiling needs backing filesystem quotas. Podman layers, durable project data
and evidence need separate capacity planning.
