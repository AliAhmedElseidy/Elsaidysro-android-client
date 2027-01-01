# Source tracking

SOURCE_VERSIONS.json is the machine-readable current observation. last_checked_at is the inspection time in UTC. last_upstream_commit_at is the upstream commit time in UTC. Human history uses Asia/Riyadh. A null previous commit means no earlier structured check was available.

The OpenSRO Git checkout is /opt/opensro/repo, origin opensro-dev/opensro, branch main. Its local HEAD is 621bf13bf54ab1a61212de8d35eb6431d28eaa37. Remote main is 8fd6fe65859526ff7f14214bd0504cf0165b5751. The 1,628 changed paths are listed in upstream/opensro-local-to-remote-paths.txt. This is a tree comparison, not a reviewed merge. Changes include enter-world bootstrap, item and skill data, and client contracts. These may affect Android integration.

Original JOBSRO source is /opt/GITHUB_IMPORT/Elsaidysro-android, origin AliAhmedElseidy/Elsaidysro-android, main. Local and remote HEAD match. Twelve working-tree changes are excluded from the commit identity.

The Android checkout was on milestone/opensro-runtime-assets at ce82e95bc9e4317ed3a37fb30489a1d898344240 before this documentation. Its GitHub repository initially had no branch refs. The local upstream remote points to the read-only JOBSRO checkout and has its push URL disabled.

On each review append an entry to UPDATE_CHECK_HISTORY.md. Preserve prior entries. Compare the new remote commit with the previous checked commit, record changed paths, and mark reviewed, adapted, integrated and tested separately. Do not infer integration from a Git ref change.

## Publication limitation

The first Git push of the existing Android history was rejected because its inherited workflow requires additional GitHub workflow permission. Publish the documentation separately until that permission is available. The full source history remains in the local checkout. A future authorized history push should preserve the existing commits and avoid triggering the legacy workflow.
