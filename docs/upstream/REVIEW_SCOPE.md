# Upstream review scope

The OpenSRO local checkout and remote main differ. The complete name-status comparison is in opensro-local-to-remote-paths.txt. It contains 1,628 paths, including 618 under apps/server/internal, 446 under apps/client-next/src and 344 under apps/client-next/tests.

Potentially relevant changes include enter-world bootstrap and equipment encoding, item and skill definitions, and client gameplay and world contracts. These are candidates for review. No remote changes were merged, adapted or tested during this audit.

The original JOBSRO main matches its remote. Its working tree includes 12 changes. The script byte comparison is in jobsro-script-comparison.json. Android's initial remote had no branch refs.
