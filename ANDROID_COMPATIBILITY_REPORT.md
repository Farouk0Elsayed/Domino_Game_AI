# Domino-AI - Android Compatibility Report

Date: 2026-12-18
Scope: remote/cloud Android build and compatibility testing of the existing Domino-AI project.
Constraint applied: **no local installation** (no WSL, Android SDK/NDK, Java, Buildozer, emulator or PATH changes on the user's Windows machine).

> **Headline result: BLOCKED.** No remote build or device-testing infrastructure is reachable from this session, so no APK was built and no Android device or emulator ran the application. Nothing in this report is a device test result. Section 13 lists the minimum actions needed to unblock.

---

## 1. Build environment and toolchain versions

### 1.1 What this session actually has (verified)

| Capability | Result |
| --- | --- |
| Operating system | Windows (`win32`) |
| Python | 3.14.0 (`C:\Python314\python.exe`) |
| pygame | pygame-ce 2.5.8 (SDL 2.32.10) |
| git | 2.52.0 installed - but the project is **not a git repository** (no remote) |
| GitHub CLI (`gh`) | **not installed** |
| GitHub credentials (`GH_TOKEN`, `GITHUB_TOKEN`) | **absent** |
| Docker | Docker Desktop installed but the daemon is **not running** (and it is local infrastructure) |
| Android SDK / NDK (`ANDROID_HOME`, `ANDROID_SDK_ROOT`) | **absent** |
| `adb` | present - **no devices attached** |
| Cloud CLIs (`gcloud`, `firebase`, `appetize`, `circleci`, `az`) | **none installed** |
| Cloud credentials (`FIREBASE_TOKEN`, `GOOGLE_APPLICATION_CREDENTIALS`, ...) | **absent** |

No external build service, repository, or device farm is connected. No service was accessed and no cost was incurred.

### 1.2 The project's Android configuration (from `buildozer.spec`, verified earlier against upstream sources)

| Setting | Value |
| --- | --- |
| Bootstrap | SDL2 (`p4a.bootstrap = sdl2`) |
| Requirements | `python3, pygame` |
| p4a `python3` recipe | currently builds Python 3.14.2 (upstream source) |
| p4a `pygame` recipe | pygame 2.1.0 (upstream source, unchanged since 2021) |
| NDK | 28c (p4a recommended) |
| NDK API | 24 (p4a recommended) |
| Target API | 33 (p4a: highest tested with SDL2) |
| Minimum API | 24 (Android 7.0) |
| Architectures | `arm64-v8a`, `armeabi-v7a` |
| Permissions | none (offline game) |
| Runtime dependencies | pygame only; all assets are procedural (icons/fonts optional) |

### 1.3 Intended remote environment (prepared, never executed)

GitHub Actions, `ubuntu-22.04` runner, build-host Python 3.12, Java 17 (Temurin), Buildozer 1.6.0, p4a at Buildozer's default branch. Workflow: `.github/workflows/android-build.yml`.

---

## 2. APK build status

**BLOCKED - no APK was built.**

- No connected cloud build environment exists.
- GitHub Actions is unreachable: no repository, no GitHub CLI, no token.
- No other remote Linux CI environment is available.
- Local building is excluded by the task's absolute constraint (and would require installing the Android SDK/NDK and Buildozer).

No failure was observed either: the build was never started. The prepared workflow has not run.

## 3. APK artifact location / download link

**None.** No Android APK artifact exists anywhere for this project.

For clarity: `dist/Domino-AI.exe` (16.5 MB) is a **Windows** PyInstaller executable, not an Android package. `assets/icon.png` is the Android launcher icon source, not an APK.

## 4. Android versions tested

None. Every requested Android version is BLOCKED (see `ANDROID_TEST_MATRIX.md`): there is no APK to install and no emulator or device farm is reachable.

| Android version | API | Status |
| --- | --- | --- |
| 7.0 (configured minimum) | 24 | BLOCKED |
| 8.0 / 9 | 26 / 28 | BLOCKED |
| 10 | 29 | BLOCKED |
| 11 | 30 | BLOCKED |
| 12 | 31 | BLOCKED |
| 13 | 33 | BLOCKED |
| 14 | 34 | BLOCKED |
| 15 | 35 | BLOCKED |
| Latest (16) | 36 | BLOCKED |

## 5. Device profiles tested

None. No emulator profile or physical device was provisioned.

## 6. Screen sizes and densities tested

None. All requested configurations (360x640 ... 1200x1920, multiple densities) are listed as BLOCKED in the matrix file.

## 7. Portrait/landscape results

None. Orientation is configured as `all` in `buildozer.spec` and the responsive layout was verified on desktop surfaces at six sizes (see section 8), but no Android device has rotated the app.

## 8. Functional gameplay test results

**On Android: none - no device ran the application.**

What was verified earlier without a device (clearly *not* device testing):

| Check | How | Result |
| --- | --- | --- |
| Desktop/headless test suite (game, AI, GUI, responsive) | `python -m unittest discover -s tests` on the Windows host with the SDL dummy driver | 65 tests, 1 pre-existing seed-dependent failure (`test_round_rules`), unchanged from the baseline |
| Responsive layout at 360x800, 390x844, 412x915, 800x1280, 1280x720, 1920x1080 | rendered screens inspected + automated bounds/overlap/touch-target tests | passing |
| Android code path (fullscreen init, `FINGERDOWN` tap navigating the menu, in-game touch button) | headless simulation with `ANDROID_ARGUMENT` set | passing |

These checks exercise logic and rendering, but they are **not** installation, frame-rendering on a real device, or gameplay verification on Android.

## 9. Crash logs and identified issues

No device logs exist - nothing ran. Known upstream risks that remain unverified:

- p4a's pygame recipe is old (2.1.0) against a Python 3.14.2 recipe; open upstream issues report pygame packaging problems (#3405 runtime SIMD blitter crash, #3097 missing `_freetype`).
- Touch, audio, and lifecycle behaviour on real devices are untested.

## 10. Screenshots from representative configurations

None from Android. Desktop renders were inspected during development but are not committed to the repository.

## 11. Unsupported configurations

Unknown - nothing could be determined without a device run. The configured floor is API 24 (Android 7.0).

## 12. Untested configurations

Everything in sections 4-7. The prepared CI workflow is also untested.

## 13. Remaining risks and recommendations

### Minimum action required from the user (remote path)

1. **For the APK build:** put the project in a GitHub repository with Actions enabled and give this session repository access (repo URL + `gh` authentication or a `GH_TOKEN`), *or* push it yourself and run the included workflow from the Actions tab. The workflow (`.github/workflows/android-build.yml`) builds the debug APK on GitHub-hosted Linux runners and uploads it as an artifact - nothing is installed on your machine. Free GitHub minutes depend on your plan; no paid service is subscribed by this project.
2. **For device testing:** authorize a cloud device service:
   - **Appetize.io** - needs an account/API token; hosted emulators can upload and interact with the APK. Paid plans would require your explicit approval.
   - **Firebase Test Lab** - needs a Google Cloud project and credentials; physical-device runs are billed, virtual devices have a limited free quota.
   - Alternatively, a physical phone connected over USB is reachable with the already-installed `adb` (no installation needed), but that is not "remote" and was therefore not used.

Once an APK exists, the version/screen matrix in `ANDROID_TEST_MATRIX.md` can be filled in and this report updated with real results.

### Technical risks

- The p4a pygame recipe may fail to compile against Python 3.14.2; the first CI run's log will show exactly where. The original configuration is documented in `buildozer.spec` and should not be changed silently.
- Even if the APK installs and launches, SDL2 rendering, touch input, rotation and long matches must still be verified on devices.
