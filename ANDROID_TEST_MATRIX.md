# Domino-AI - Android Test Matrix

Date: 2026-12-18
Status legend: **PASS** = ran and worked · **FAIL** = ran and broke · **PARTIAL** = ran with issues · **NOT TESTED** = an available setup was not exercised · **BLOCKED** = a prerequisite is missing, so the test could not start.

> **All entries are BLOCKED** by the same prerequisite: no Android APK exists (no reachable remote build environment in this session) and no emulator/device farm is connected. No device profile was provisioned, so none is claimed. Details: `ANDROID_COMPATIBILITY_REPORT.md`.

## 1. Android version / API matrix

| Android Version | API | Device Profile | Resolution | Orientation | Installation | Launch | Gameplay | Result |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Android 7.0 (configured minimum) | 24 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |
| Android 8.0 | 26 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |
| Android 9 | 28 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |
| Android 10 | 29 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |
| Android 11 | 30 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |
| Android 12 | 31 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |
| Android 13 | 33 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |
| Android 14 | 34 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |
| Android 15 | 35 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |
| Latest available (Android 16) | 36 | not provisioned | - | - | NOT TESTED | NOT TESTED | NOT TESTED | BLOCKED |

## 2. Screen size / density matrix

Densities and navigation modes would be varied per profile once a device farm is available; nothing was rendered on Android.

| Class | Resolution | Orientation | Density / navigation mode | Status |
| --- | --- | --- | --- | --- |
| Small phone | 360 x 640 | portrait / landscape | varied per profile | BLOCKED |
| Small phone | 360 x 800 | portrait / landscape | varied per profile | BLOCKED |
| Small phone | 375 x 812 | portrait / landscape | varied per profile | BLOCKED |
| Standard phone | 390 x 844 | portrait / landscape | varied per profile | BLOCKED |
| Standard phone | 412 x 915 | portrait / landscape | varied per profile | BLOCKED |
| Standard phone | 432 x 960 | portrait / landscape | varied per profile | BLOCKED |
| Large phone | 480 x 1040 | portrait / landscape | varied per profile | BLOCKED |
| Large phone | 480 x 1080 | portrait / landscape | varied per profile | BLOCKED |
| Tablet | 600 x 960 | portrait / landscape | varied per profile | BLOCKED |
| Tablet | 800 x 1280 | portrait / landscape | varied per profile | BLOCKED |
| Tablet | 1200 x 1920 | portrait / landscape | varied per profile | BLOCKED |

Densities and navigation modes would be varied per profile once a device farm is available; no emulator booted, so nothing was rendered or confirmed at any of these resolutions.

## 3. Orientation matrix

| Scenario | Expected behaviour | Status |
| --- | --- | --- |
| Rotate on the main menu | layout recalculates, menu usable | BLOCKED |
| Rotate during an active match | game state preserved, board re-laid out | BLOCKED |
| Portrait gameplay | board/table/hand visible and playable | BLOCKED |
| Landscape gameplay | board/table/hand visible and playable | BLOCKED |

## 4. Functional checklist

| Function | Verified on desktop/headless | Verified on Android |
| --- | --- | --- |
| Application installs | n/a | BLOCKED |
| Application launches (no black screen / crash) | n/a | BLOCKED |
| Main menu renders | PASS (rendered headless) | BLOCKED |
| Player vs AI flow | PASS (automated tests) | BLOCKED |
| Player vs Player flow | PASS (automated tests) | BLOCKED |
| Difficulty selection | PASS (automated tests) | BLOCKED |
| Target score selection | PASS (automated tests) | BLOCKED |
| Touch input (tap tiles/buttons) | PASS (event-conversion tests) | BLOCKED |
| Tile selection / placement, both board ends | PASS (automated tests) | BLOCKED |
| Boneyard drawing and pass logic | PASS (automated tests) | BLOCKED |
| Winning / blocked / drawn round conditions | PASS (automated tests) | BLOCKED |
| Restarting a match | PASS (automated tests) | BLOCKED |
| Responsive layout (6 sizes, bounds/overlap checks) | PASS (automated tests) | BLOCKED |
| Orientation change keeps state | PASS (resize test on desktop surface) | BLOCKED |
| Stability over repeated launches/matches | PARTIAL (desktop suite only) | BLOCKED |

"Verified on desktop/headless" comes from the existing test suite and headless SDL runs; it is not device evidence.
