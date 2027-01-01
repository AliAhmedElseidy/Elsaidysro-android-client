# APK analysis

Artifact: releases/OpenSRO-Android-v0.6.0-debug.apk on the VPS. APKs are not committed.

| Field | Observed |
|---|---|
| SHA-256 | eca54d9cb0482ad6e2e9892cc102ee3b9ddb4fc3176b89f5316ff785c2ae8409 |
| Bytes | 36,482,307 |
| Package | org.elsaidy.opensro.android |
| Version | 0.6.0, code 6 |
| SDK | min 24, target 36, compile 36 |
| Native ABI | arm64-v8a |
| Signing | Debug certificate, APK schemes v2 and v3 verified |
| Certificate SHA-256 | 527f45a27fcde34032eefc7e82ccc85d1bd2a023ba78f9248a76682c2cc52e22 |

A separate HTTPS download matched the local size and hash. ZIP integrity passed and no duplicate paths were found. The archive contains AndroidManifest.xml, resources.arsc, classes.dex, libc++_shared.so and libgodot_android.so. Both native libraries are AArch64 with 16 KiB load alignment. The manifest enables native library extraction. The certificate matches v0.5.0.

The resource tool reports a missing themed_icon.xml reference in both v0.5.0 and v0.6.0. Its connection to the earlier handset failure is unproven. ADB subsequently installed the exact v0.6.0 APK on SM-A165F with Success and the package manager reported version code 6. The earlier manual failure has no captured error. Installation does not prove runtime gameplay.
