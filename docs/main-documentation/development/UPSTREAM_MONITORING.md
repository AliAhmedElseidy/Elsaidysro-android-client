# Upstream monitoring proposal

No scheduled or automatic workflow has been enabled. The Android repository was public with push permission at this check. Verify Actions settings, branch protections, repository permissions and upstream read access before enabling anything.

A proposed workflow should run on workflow_dispatch first. Add a schedule only after review. Read upstream Git refs without writing to those repositories. Fetch the previous and new commits into a temporary bare repository, compare trees with rename detection disabled and record changed paths. Use the tracked last_checked_at and last_upstream_commit_at fields separately. Append an observation to the history even when no change is found. Record whether changes touch server enterworld, transport, game movement, items, skills or asset contracts.

Prefer uploading a report artifact or opening a dedicated Android documentation pull request. An artifact-only job needs contents: read. A PR-writing job needs explicitly approved contents: write and pull-requests: write for the Android repository, with no upstream credentials granted write access. Protect the default branch and require human review. Never auto-merge or cherry-pick.

Git ls-remote alone cannot report changed paths. Shallow or rewritten history may require fetching both trees. Report unavailable commits rather than guessing. GitHub-hosted runners cannot access VPS-only paths. The local JOBSRO working tree cannot be monitored remotely. The initial Android repository workflow includes a legacy publishing job. Review its triggers and do not dispatch its publish option. No workflow changes were made for this audit.
