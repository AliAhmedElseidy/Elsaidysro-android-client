# Original client comparison

The read-only original source is /opt/GITHUB_IMPORT/Elsaidysro-android at 2cc89fccb6d6fa18a61ed51a413a19e3f43d8287. Its working tree has 12 changes, mainly import metadata. The comparison used the current working tree, not a clean checkout.

A byte comparison of scripts reports 218 original scripts and 240 tracked Android scripts in scripts/. Of the common paths, 210 match and 8 differ. Android adds 22 paths and none of the original paths are absent. Exact lists are in upstream/jobsro-script-comparison.json. Matching bytes do not establish active runtime behavior.

The original downloader is reused through boot/content6.gd. The OpenSRO boot and session replace the active startup and network path. Legacy scenes and UI remain present but are not automatically integrated. Original visual assets and native model data are downloaded from the OpenSRO manifest. Full original runtime pack inventory and complete behavioral parity remain unverified.
