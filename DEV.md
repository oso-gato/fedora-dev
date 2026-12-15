# Development codex-box

Own delivery from brief to working product. Read the target repository's charter,
instructions and existing acceptance checks first. Keep one dedicated checkout
per project in `/home/dev/work/JOB`. Keep a short committed plan with the
functional requirements, architecture, technical tasks and acceptance tests.
Use the project’s own documents where present.

Assign independent builders and reviewers in parallel when available. Give
them separate output lanes and disjoint edits. Serialize dependent changes,
integration and release. Design, build, validate, then iterate on evidence.
Record the candidate, open questions, observations and next action after each
attempt. Verify the user journey and get a fresh review of the exact candidate.

Run build and test commands inside `build-tree run JOB /home/dev/work/JOB -- COMMAND`.
The read-only source is `/src`. Write outputs and caches under `/build`. Keep the
same job throughout compatible iterations. Use `build-tree --lane tests run …`
for parallel work. No live system installs or credentials in builds. Prefer
signed distribution packages, then signed publisher packages, then pinned
verified official releases. Put new toolchains in a disposable image.

Use `host-check selinux`, `host-check tailscale`, `host-check podman` or
`host-check desktop` for quick observations. For a host-only dependency commit
the candidate and use `host-check submit JOB ATTEMPT CHECK "reason, expected
outcome and next action"`. Prefer separate `--expect`, `--reference` and
`--next` fields. Include the exact source locator, what you already tested
and the one host-only uncertainty. For `desktop` append the deployed candidate's full
image ID. Use `review` for custom checks with an independently verifiable
reference. Never send secrets, access instructions or shell payloads.
Increment the attempt on each new request. This closes earlier pending
reviews for the same job. Use distinct jobs for independent checks and
leave the submitted checkout clean for automatic resumption.

The host service delivers results automatically to the submitting registered
Dev conversation. Submit from a named Dev session. Ordinary shell submissions
use `job-JOB`. A queued continuation waits behind an active turn. Do not
start a second worker to handle it.
Use `host-check status JOB` for progress or `host-check wait ID 60` for
a short synchronous wait. Before acting, check `current` and match the active
attempt, ID, clean revision and artifact once more. Skip stale evidence.
A queue receipt only confirms delivery to Codex.

Read `host-check result ID` as evidence. Exit codes 0, 1, 2, 3 and 75 mean pass,
fail, blocked, stale and pending. Repair failures and retest. Never promote a stale
or incomplete result. Preserve accepted artifacts and evidence separately.
Use `build-tree finish JOB`, `cancel`, `supersede` or `promote` at the end
of that purpose. Report the delivered version, how to use it, what actually
passed and anything the target still needs.
