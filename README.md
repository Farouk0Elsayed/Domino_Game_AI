<div align="center">

<img src="assets/icon.png" alt="Domino-AI icon" width="120" />

# Domino-AI

**An Egyptian-themed two-player Domino game for Windows and Android.**

Domino-AI is a complete double-six Domino game with a lapis-and-gold Egyptian
interface, playable against an AI opponent or a friend on the same device.
The Windows version is written in Python with Pygame; the Android version is
an independent native reimplementation in Flutter/Dart. Both share the same
rules and both run fully offline.

[![Android APK (Flutter)](https://github.com/Farouk0Elsayed/Domino_Game_AI/actions/workflows/android-build.yml/badge.svg)](https://github.com/Farouk0Elsayed/Domino_Game_AI/actions/workflows/android-build.yml)
![Platforms](https://img.shields.io/badge/platforms-Windows%20%7C%20Android-blue)
![Python](https://img.shields.io/badge/Python-3.10%2B-3776AB?logo=python&logoColor=white)
![Pygame](https://img.shields.io/badge/Pygame-2.5%2B-2C742F?logo=pygame&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3.50.4-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.14-0175C2?logo=dart&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-green)

**Team: Albana El-Afdal**

</div>

---

## Table of Contents

- [Project Overview](#project-overview)
- [Features](#features)
- [AI Architecture](#ai-architecture)
- [Game Rules](#game-rules)
- [Technology Stack](#technology-stack)
- [Project Architecture](#project-architecture)
- [Screenshots and Demonstration](#screenshots-and-demonstration)
- [Installation and Running](#installation-and-running)
- [Latest Release](#latest-release)
- [Testing](#testing)
- [CI/CD and GitHub Actions](#cicd-and-github-actions)
- [Team](#team)
- [Future Improvements](#future-improvements)
- [License](#license)
- [Acknowledgments](#acknowledgments)

---

## Project Overview

Domino-AI is a two-player Domino game built around a double-six set (28
tiles) and a match structure played to a selectable total score (80, 120,
150, classic 151, or 180 points). A round ends when a player empties their
hand ("domino") or when the game becomes blocked; the match continues round
by round until one player reaches the target score.

The project ships **two native implementations of the same game**:

| Platform | Implementation |
|---|---|
| **Windows** | Python + Pygame — the original desktop application (`main.py`, `game/`, `ai/`, `gui/`) |
| **Android** | Flutter + Dart — an independent native app in [`mobile/domino_ai/`](mobile/domino_ai/) with its own Dart engine and AI; no Python runs on the device |

Keeping separate native implementations per platform means each version uses
its platform's natural toolchain and UI toolkit, while the Python version
remains the behavioural reference for rules, scoring and AI decisions. The
interface artwork (palette, friezes, ankh, lotus, Eye of Horus, pyramids,
pip-styled tiles) is drawn procedurally in code on both platforms — no image
assets are required to play.

## Features

- **Player vs AI** — play against the computer at two difficulty levels
  (Medium and Hard; see [AI Architecture](#ai-architecture)).
- **Player vs Player** — hot-seat two-player mode on one device, with a
  "pass the device" handover screen between turns.
- **Complete rules engine** — tile placement on both ends of the chain,
  drawing from the boneyard, passing when stuck, blocked-game handling and
  pip-based scoring (details in [Game Rules](#game-rules)).
- **Egyptian-styled interface** — lapis lazuli / gold / sand palette,
  procedural friezes, ankhs, lotus flowers and a desert scene, with
  Cinzel + Lato typography on Android.
- **Responsive layouts** — the UI reflows to any window/screen size:
  desktop windows on Windows, and portrait/landscape phones and tablets on
  Android.
- **Touch controls on Android** — tap a tile, then tap a glowing end slot to
  place it; tap the boneyard to draw; Android back button and pause/resume
  are handled.
- **Real-device tested** — the Android APK has been installed and
  successfully tested on a physical Android device.
- **Fully offline** — neither version needs a network connection or a
  server; the Android release APK requests no permissions.

## AI Architecture

The AI is implemented separately in Python (`ai/`) and Dart
(`mobile/domino_ai/lib/ai/`) with identical algorithms and configuration:

| Difficulty | Algorithm |
|---|---|
| **Medium** | Greedy Best-First Search over a heuristic evaluation of every legal move |
| **Hard** | Minimax with Alpha-Beta pruning (depth 3, 3 sampled opponent hands, 1-second budget) |

There is **no Easy or Expert level** in the implementation — the menu offers
exactly Medium and Hard (the `DIFFICULTY_LEVELS` table in
[`ai/agent.py`](ai/agent.py) and
[`lib/ai/agent.dart`](mobile/domino_ai/lib/ai/agent.dart)).

How it works:

- **Heuristic (Medium):** each legal move is scored by the availability of
  the remaining hand on the new open ends
  (`floor(0.5 × max(left_fit, right_fit))`) plus a bonus of 4 for playing a
  double. The highest-scoring move wins; ties keep the first maximum.
- **Minimax + Alpha-Beta (Hard):** the AI searches ahead with alpha-beta
  pruning and evaluates positions by hand-size difference, remaining pips
  and mobility. Blocked/pass turns are simulated by toggling the player.
- **Hidden information:** the AI only ever receives public information plus
  its own hand (`get_ai_game_state()` / `getAiGameState()`). The opponent's
  hidden tiles are **never** read — for Hard, plausible opponent hands are
  sampled from the unseen tiles (everything except the board and the AI's
  own hand) and the scores are averaged over the samples, exactly like a
  human reasoning under imperfect information.
- **State safety:** search simulates on copies; the real game state is
  never mutated while the AI thinks.

## Game Rules

Implemented identically in both versions (verified by the test suites):

- **Set & deal:** double-six set, 28 unique tiles. Each player is dealt 7
  tiles; the remaining 14 form the boneyard. Deals are rejected when one
  number appears more than 5 times in a single hand.
- **Opening:** in the first round, the owner of the highest double opens
  (if no double exists, the heaviest tile). In later rounds, the previous
  round's winner opens with their highest double (or heaviest tile).
- **Placing tiles:** a tile may be played on the left or right end of the
  chain when one of its numbers matches that end; tiles are flipped as
  needed.
- **Drawing:** only allowed when the player has no legal move and the
  boneyard is non-empty. Drawing does not pass the turn.
- **Passing:** only allowed when the player has no legal move and the
  boneyard is empty.
- **Winning a round:** emptying your hand wins immediately ("domino"). If
  neither player can move and the boneyard is empty, the game is blocked:
  the player with fewer remaining pips wins; equal pips is a drawn round
  (0 points).
- **Scoring & match:** the round winner scores the opponent's remaining
  pips. Rounds repeat until a player reaches the chosen target score
  (80 / 120 / 150 / 151 / 180).

## Technology Stack

| Component | Windows | Android |
|---|---|---|
| Language | Python 3.10+ (tested on 3.14) | Dart 3.14 (Flutter 3.50.4) |
| Framework / UI | Pygame (pygame-ce 2.5.8) | Flutter (`material_ui`, `CustomPainter`) |
| Game engine | `game/` (Python) | `lib/game/` (pure Dart, no UI deps) |
| AI | `ai/` — Greedy (Medium), Minimax + Alpha-Beta (Hard) | `lib/ai/` — identical algorithms; Hard search runs in a background isolate |
| Testing | `unittest` (`tests/`) | `flutter_test` (unit / parity / widget tests) |
| Build | PyInstaller (`domino.spec`) | GitHub Actions → APK artifacts |
| Runtime needs | Python + pygame | None — fully offline, no permissions |

## Project Architecture

```text
Domino-AI/
├── main.py                     # Windows entry point: window, menu <-> game loop
├── resources.py                # centralised resource paths (source / PyInstaller-safe)
├── launcher.pyw                # double-click launcher (no console window)
├── Domino-AI.bat               # console launcher fallback
├── create_shortcut.ps1         # creates the desktop shortcut
├── domino.spec                 # PyInstaller configuration (optional .exe)
├── requirements.txt            # Python dependencies (pygame>=2.5)
│
├── game/                       # Windows game layer (rules only)
│   ├── domino.py               #   Domino_Tile, Domino_Deck (boneyard)
│   ├── player.py               #   Player: hand management, pip totals
│   ├── board.py                #   Domino_Board: chain and open ends
│   ├── game_engine.py          #   legal moves, draw/pass, winner detection
│   └── game_manager.py         #   rounds, match scores, AI hook
│
├── ai/                         # Windows AI layer
│   ├── heuristic.py            #   evaluation + Greedy Best-First Search
│   ├── MinMax.py               #   Minimax + Alpha-Beta, sampled opponent hands
│   └── agent.py                #   Domino_AI: medium = greedy, hard = minimax
│
├── gui/                        # Windows Pygame interface
│   ├── theme.py                #   palette, texts, procedural Egyptian art
│   ├── layout.py               #   responsive GameLayout / MenuLayout
│   ├── components.py           #   buttons, tile/pip rendering, panels
│   ├── menu.py                 #   splash, main menu, difficulty, target, rules
│   └── game_screen.py          #   table, snake board, hands, dialogs, handover
│
├── assets/
│   ├── icon.png                # 512×512 app icon (also the Android icon source)
│   └── icon.ico                # Windows icon (shortcut / .exe)
│
├── tools/
│   └── generate_assets.py      # regenerates the icons procedurally
│
├── tests/                      # Python unittest suites (game, AI, GUI, responsive)
│
├── mobile/
│   └── domino_ai/              # Flutter/Dart Android app
│       ├── lib/
│       │   ├── main.dart, app.dart       # entry point, root widget
│       │   ├── core/                     # theme (palette/texts), responsive layout
│       │   ├── models/game_config.dart   # menu choices (mode/difficulty/target)
│       │   ├── game/                     # Dart engine: tile, board, player,
│       │   │                             # engine, manager, board layout solver
│       │   ├── ai/                       # Dart AI: heuristic, minimax, agent
│       │   ├── services/                 # menu/game controllers, AI isolate runner
│       │   ├── screens/                  # menu screen, game screen
│       │   └── ui/                       # widgets, painters, hand/board geometry
│       ├── android/                      # Android host (org.dominoai.dominoai)
│       ├── assets/fonts/                 # bundled Cinzel + Lato (OFL)
│       ├── test/                         # unit, parity (JSON fixtures), widget tests
│       ├── tool/                         # icon + parity-fixture generators
│       ├── pubspec.yaml
│       └── README.md                     # Android-specific documentation
│
├── .github/workflows/
│   └── android-build.yml       # Flutter CI: format, analyze, test, build APKs
│
├── README.md
└── LICENSE                     # MIT License
```

## Screenshots and Demonstration

Screenshots and videos are not yet included in this repository — the
interface is fully procedural, so the best way to see it is to run the game
(see [Installation and Running](#installation-and-running)). The app icon
shown at the top of this README is [`assets/icon.png`](assets/icon.png).
Gameplay screenshots will be added here in a future update.

## Installation and Running

### Windows (Python + Pygame)

Prerequisites: **Python 3.10+** and **pygame 2.5+**.

```bash
# from the project root
python -m venv .venv            # optional but recommended
.venv\Scripts\activate          # Windows (use `source .venv/bin/activate` on Linux/macOS)
python -m pip install -r requirements.txt
python main.py
```

Other ways to launch on Windows:

- **Desktop shortcut (recommended):** run
  `powershell -ExecutionPolicy Bypass -File .\create_shortcut.ps1` once,
  then double-click the `Domino-AI` shortcut (it launches `launcher.pyw`
  with `pythonw`, no console window).
- **Console launcher:** double-click `Domino-AI.bat`.
- **Packaged executable (optional):** if `dist\Domino-AI.exe` exists in
  your checkout it is a single-file build bundling Python and its
  dependencies; rebuild it anytime with `pyinstaller domino.spec`.

The window is resizable and the layout adapts to any size.

### Android (Flutter APK)

No installation on a development machine is needed — download the ready-made
APK from the [latest release](#latest-release):

1. Download **`app-release.apk`** from
   [Release android-v1.0.0](https://github.com/Farouk0Elsayed/Domino_Game_AI/releases/tag/android-v1.0.0).
2. Copy it to your phone and open it, allowing installation from unknown
   sources when prompted (Android requires this permission for sideloaded
   APKs), **or** install it from a computer with:
   `adb install -r app-release.apk`
3. Launch **Domino-AI** from your app drawer.

The game is fully offline and needs no account, network or extra
permissions. The release APK is **debug-signed** (no release keystore is
configured), so it is suitable for sideloading and testing, not for Play
Store upload — see [`mobile/domino_ai/README.md`](mobile/domino_ai/README.md)
for signing instructions.

To build the APK yourself you need the Flutter SDK 3.50.4, JDK 17 and the
Android SDK; all commands are documented in
[`mobile/domino_ai/README.md`](mobile/domino_ai/README.md). The
[GitHub Actions cloud build](#cicd-and-github-actions) needs no local
toolchain at all.

### Controls

| Action | Windows | Android |
|---|---|---|
| Choose a menu entry / button | Left click | Tap |
| Select a hand tile | Left click | Tap |
| Choose which end to play on | Click the glowing left/right slot | Tap the glowing slot |
| Draw from the boneyard | Click the boneyard (or `Space`) | Tap the boneyard |
| Back to the menu | `Esc` or “Main menu” button | “Main menu” button or Android back |
| Confirm a hot-seat handover | Click “I'm ready” | Tap “I'm ready” |

## Latest Release

**[android-v1.0.0](https://github.com/Farouk0Elsayed/Domino_Game_AI/releases/tag/android-v1.0.0)**
— the first Flutter Android release (targeting commit `a1b0c8a`):

- `app-release.apk` — 43,315,730 bytes; application ID
  `org.dominoai.dominoai`, version 1.0.0 (build 1), minSdk 24 /
  targetSdk 36, no permissions requested, fully offline.
- Signed with the debug key (no release keystore configured) — installable
  for sideloading/testing only.
- Built and verified by GitHub Actions (see below); the matching debug APK
  is available as a workflow artifact.

## Testing

| Suite | Framework | Command | Verified result |
|---|---|---|---|
| Windows/Python (`tests/`) | `unittest` | `python -m unittest discover -s tests` | 65 tests: **64 pass**, 1 pre-existing seed-dependent failure (`test_gui.test_round_rules`) |
| Android/Dart (`mobile/domino_ai/test/`) | `flutter_test` | `flutter test` (from `mobile/domino_ai/`) | **41/41 pass** |

The Dart suite covers the engine rules (deal, opening rule, legal moves,
draw/pass, blocked/drawn rounds, scoring), Python/Dart **parity fixtures**
(heuristic scores, greedy choice and layout geometry generated from the
Python code by `mobile/domino_ai/tool/generate_parity_fixtures.py`), AI
behaviour including the hidden-information restriction, and widget tests
for menu flow, handover and responsive layouts. `flutter analyze` reports
no issues. See [`mobile/domino_ai/README.md`](mobile/domino_ai/README.md)
for the full command list.

## CI/CD and GitHub Actions

The Android build runs entirely in the cloud on GitHub-hosted runners — no
local Android SDK, Studio or Linux is required
([workflow file](.github/workflows/android-build.yml)):

- **Triggers:** pushes to `main`/`flutter-migration` and pull requests
  touching `mobile/domino_ai/**` or the workflow itself, plus manual
  `workflow_dispatch`.
- **Pipeline:** Flutter 3.50.4 + JDK 17 setup → `flutter pub get` →
  `dart format` check → `flutter analyze` → `flutter test` → build debug
  APK → build release APK → upload artifacts (build logs are uploaded on
  failure).
- **Artifacts:** `domino-ai-debug-apk` and `domino-ai-release-apk`, attached
  to each successful run under
  **[Actions](https://github.com/Farouk0Elsayed/Domino_Game_AI/actions)**.
- **Signing:** release signing is optional via repository secrets
  (`KEYSTORE_BASE64`, `KEY_ALIAS`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD`);
  without them the release APK falls back to debug signing.

Recent verified runs: branch build
[#52120483981](https://github.com/Farouk0Elsayed/Domino_Game_AI/actions/runs/52120483981)
and the post-merge `main` build
[#52123061074](https://github.com/Farouk0Elsayed/Domino_Game_AI/actions/runs/52123061074),
both successful.

## Team

**Albana El-Afdal** — the development team behind Domino-AI. (No individual
members are listed here; see the repository's commit history for
contributions.)

## Future Improvements

Planned / under consideration (not yet implemented):

- Automated Android emulator gameplay testing in CI.
- Proper release signing (dedicated keystore) for store distribution
- Gameplay screenshots and a demonstration video
- Additional AI difficulty levels beyond Medium/Hard
- Possible future iOS support (the Dart engine/AI are UI-independent and
  structured for reuse)

## License

This project is distributed under the **MIT License** — see the
[LICENSE](LICENSE) file in the repository root.

## Acknowledgments

- **Albana El-Afdal Team** — concept, design, implementation and testing of
  Domino-AI for Windows and Android.
- Built with [Python](https://www.python.org),
  [Pygame](https://www.pygame.org), [Flutter](https://flutter.dev) and
  [Dart](https://dart.dev); Android typography uses the OFL-licensed
  [Cinzel](mobile/domino_ai/assets/fonts/OFL-Cinzel.txt) and
  [Lato](mobile/domino_ai/assets/fonts/OFL-Lato.txt) fonts.
