# Gameplay HUD integration and avatar verification

## Change

The OpenSRO world now instantiates the existing JOBSRO `UiTopHud` and feeds it
the selected character name, level, current HP/MP, and maximum HP/MP. The world
HUD remains responsible for map, chat, and gameplay controls; its duplicate
player card is hidden while the original player frame is active. No original
art or UI interactions were redesigned.

## Verification

Validation ran in an isolated copy of the clean VPS project checkout at
`/opt/opensro-android-client`; the checkout itself was not changed. The copy
used Godot 4.7.2 and the generated Jangan assets present on the VPS.

| Check | Result |
|---|---|
| Headless editor import | Completed |
| Protocol codec suite | 17 groups passed |
| Jangan asset smoke scene | `failures=0`; avatar model, animation, equipment, and local terrain checks passed |
| World scene regression | `failures=0`; player GLB/skeleton/animation attach, HUD state and max-vitals refresh, terrain, NPC lifecycle, and panels passed |
| Isolated Android debug export | Signed export completed; package `org.elsaidy.opensro.hudprobe`, version code 6 |

The isolated APK SHA-256 is
`555d9b46eccecd55890b440b6757fabfc20967a9a3e68d08a6f023cd013ec06d`.
Godot selected Android build tools 34.0.0 as a fallback for the configured
target SDK. This was an automated export, not an installation or device test.

## Avatar limits

The scene regression confirms that a player GLB, skeleton, animation player,
and two equipment parts attach to the world scene. This verifies entity/model
creation, not a rendered or live Android frame. The existing `avatar_world_probe`
could not mount runtime asset packs in this isolated copy. The prior avatar
report records a local rendered probe and a Samsung A16 attempt blocked by its
locked state; no connected ADB device was available during this run. Whether
the character is visibly rendered in an authenticated OpenSRO world therefore
remains unverified.

## Next milestone

With an unlocked Samsung A16 connected, enter an authenticated world, capture a
frame showing the player on native terrain with the original top frame, and
confirm that server vitals update it. The next independent Protocol 35 feature
after that check is remote-player spawn appearance and equipment synchronization.
