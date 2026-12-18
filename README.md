# Domino-AI

An Egyptian-themed Domino game for desktop and Android, written in Python with pygame - two players, a classic double-six set and an AI opponent built on heuristics, Minimax and Alpha-Beta pruning.

---

## Overview

Domino-AI is a complete two-player Domino game (double-six set, 28 tiles) with an Egyptian-styled interface inspired by lapis lazuli, gold and sand. The game can be played **Player vs AI** or **Player vs Player** (hot-seat on one device), and a match runs until one player reaches a chosen total score (classic dominoes: 151 points).

The AI is the heart of the project: a heuristic evaluation drives a Greedy Best-First player at *Medium* difficulty, while *Hard* uses Minimax with Alpha-Beta pruning over sampled opponent hands - the AI never reads the hidden tiles, it reasons under imperfect information like a human would.

The graphical interface is drawn entirely in code (no image assets): an Egyptian palette, procedural friezes, ankhs, lotus flowers and a desert scene, plus domino tiles rendered with pips. The interface is fully responsive: it reflows to desktop windows, phones and tablets, in portrait and landscape, and accepts both mouse and touch input.

| Platform | Status |
| --- | --- |
| Windows desktop | Supported - runs from source, a desktop shortcut or a packaged `.exe` |
| Android | Source and build configuration ready (Buildozer); the APK must be built on a Linux/WSL machine and has **not** been built or tested on a physical device in this environment |

---

## Features

- **Classic domino gameplay** - double-six set, 7 tiles per player, 14-tile boneyard.
- **Player vs AI** - Medium (Greedy Best-First Search over a heuristic) and Hard (Minimax + Alpha-Beta pruning with opponent-hand sampling).
- **Player vs Player** - hot-seat on one device with a "pass the device" handover screen.
- **Match play** - rounds repeat until a player reaches the target score: 151 (classic, default), or 80 / 120 / 150 / 180 chosen on the start screen.
- **Complete round rules** - highest-double opening, winner opens the next round, draw-then-pass when stuck, blocked-game resolution, drawn rounds when blocked with equal points.
- **Egyptian visual identity** - procedural art only (friezes, Eye of Horus, ankhs, lotus flowers, pyramids, felt table), no external image files required.
- **Responsive GUI** - automatic layout for any screen size, portrait or landscape, with scaled fonts, adaptive domino sizes and a board that fills the table.
- **Touch support** - finger events are translated to the existing mouse handlers, so taps work on Android without a separate input path; no keyboard is required to play.
- **Windows integration** - desktop launcher (`.pyw`, no console window), desktop shortcut with the application icon, and an optional single-file `.exe` (PyInstaller).
- **Android packaging configuration** - Buildozer spec for a python-for-android SDL2 build of the same pygame code.
- **Test suite** - unit, AI, GUI/integration and responsive-layout tests (65 tests).

---

## Game Rules

The rules implemented by the engine (`game/game_engine.py`, `game/game_manager.py`):

- **Set**: double-six dominoes, 28 tiles. Each player is dealt 7 tiles; the remaining 14 form the boneyard. Deals where one number appears more than 5 times in a hand are rejected and reshuffled.
- **Opening**: the first round of a match is opened by the player holding the highest double; if nobody has a double, the heaviest tile opens. Every following round is opened by the winner of the previous one (a drawn round falls back to the highest-double rule).
- **Playing**: a tile can be placed on either open end of the chain if one of its halves matches that end.
- **No legal move**: draw tiles from the boneyard (one at a time) until you can play. Drawing does not pass the turn.
- **Boneyard empty and no move**: the turn passes automatically.
- **Winning a round**: the first player to empty their hand wins the round and scores the opponent's remaining pip total.
- **Blocked game**: when nobody can move and the boneyard is empty, the player with the lowest remaining pip total wins.
- **Blocked with equal points**: the round is a draw (no points) and a new round is dealt - the game never loops on passes.
- **Match**: rounds repeat until a player's cumulative score reaches the target (151 by default), crowning the match winner.

---

## AI Architecture

The AI layer lives in `ai/` and only receives information a human player would also see:

```
ai/
├── agent.py      # Domino_AI: difficulty configuration and move dispatch
├── heuristic.py  # Domino_Heuristic: move scoring + Greedy Best-First Search
└── MinMax.py     # MinMax: Minimax with Alpha-Beta pruning and hand sampling
```

**Agent (`ai/agent.py`)** - `Domino_AI` maps a difficulty to an algorithm:

| Difficulty | Algorithm | Configuration |
| --- | --- | --- |
| Medium | Greedy Best-First Search over the heuristic | - |
| Hard | Minimax with Alpha-Beta pruning | depth 3, 3 sampled opponent hands, 1 s time budget |

**Heuristic (`ai/heuristic.py`)** - every legal move is scored by estimating how many tiles of the remaining hand will still fit the new open ends on the next turn, plus a +4 bonus for getting rid of a double (doubles only match one number). `greedy_Best_First_Search` evaluates all legal moves and returns the best `(tile, side, score)`.

**Minimax + Alpha-Beta (`ai/MinMax.py`)** - the search simulates play on copied states (the real game state is never mutated). Because the opponent's hand is hidden, each search iteration samples a plausible opponent hand from the tiles the AI cannot see (opponent hand + boneyard), runs Alpha-Beta to a depth of 3 and averages the scores over the samples. Leaf states are evaluated by hand-size advantage, shedding heavy tiles and keeping mobility (tiles that match the open ends). Terminal wins/losses use a large sentinel score (10000).

**Imperfect information** - `Game_Engine.get_ai_game_state()` exposes only the AI's own hand, the board, the open ends, the opponent's hand *size* and the boneyard *size*. The opponent's actual tiles are never included in the state the AI receives (`tests/test_ai.py` verifies this).

**Limitations** - the search is depth-limited with random sampling (no determinisation across full games, no transposition table), and it is tuned for two players. On large branching positions the 1-second budget can cut the samples short; the agent then falls back to the best move found so far (first legal move if none).

---

## Technology Stack

- **Python 3** (developed and tested with Python 3.14.0)
- **pygame / pygame-ce 2.5.8** (SDL 2.32.10) - the only runtime dependency (`requirements.txt`: `pygame>=2.5`). On Android, python-for-android's own `pygame` recipe is used instead (currently pygame 2.1.0, see the Android notes).
- **arabic-reshaper**, **python-bidi** - listed as optional in `requirements.txt`; they are not used by the current GUI
- **unittest** - test framework (standard library)
- **PyInstaller 6.22.3** - optional Windows executable packaging (`domino.spec`)
- **Buildozer + python-for-android** - Android packaging (`buildozer.spec`), SDL2 bootstrap with the `pygame` recipe

No web framework, database, networking or online service is used.

---

## Project Structure

```text
Domino-AI/
├── main.py                  # entry point: window setup, menu <-> game loop, resize handling
├── resources.py             # centralised resource paths (source, PyInstaller, Android-safe)
├── requirements.txt         # runtime dependencies
├── README.md
│
├── game/                    # game layer (rules only, no AI, no GUI)
│   ├── domino.py            # Domino_Tile, Domino_Deck (boneyard)
│   ├── player.py            # Player (human or AI)
│   ├── board.py             # Domino_Board: the chain and its open ends
│   ├── game_engine.py       # rules: legal moves, validation, draw/pass, winner detection
│   └── game_manager.py      # facade for the GUI: rounds, turns, match scores, AI hook
│
├── ai/                      # AI layer
│   ├── heuristic.py         # heuristic evaluation + Greedy Best-First Search
│   ├── MinMax.py            # Minimax + Alpha-Beta with sampled opponent hands
│   └── agent.py             # Domino_AI: medium = greedy, hard = minimax
│
├── gui/                     # GUI layer (pygame)
│   ├── theme.py             # palette, texts, fonts, procedural drawing helpers
│   ├── layout.py            # central responsive layout (GameLayout / MenuLayout)
│   ├── touch.py             # touch/platform compatibility (finger -> mouse events)
│   ├── components.py        # Button, tile drawing, text helpers
│   ├── menu.py              # splash, main menu, difficulty, target score, rules
│   └── game_screen.py       # table, snake board layout, hands, boneyard, dialogs
│
├── assets/
│   ├── icon.png             # 512x512 application icon (Android / buildozer)
│   └── icon.ico             # multi-size Windows icon (shortcut, .exe)
│
├── tools/
│   └── generate_assets.py   # regenerates the icons procedurally
│
├── tests/
│   ├── test_game.py         # deck, moves, winner, blocked/tie handling, opening rules
│   ├── test_ai.py           # agent, heuristic, minimax, imperfect information
│   ├── test_gui.py          # menu, rendering, full rounds, match flow, adaptive board
│   └── test_responsive.py   # layouts at 6 screen sizes, touch input, resource paths
│
├── launcher.pyw             # double-click launcher (no console), error dialogs
├── Domino-AI.bat            # console launcher fallback
├── create_shortcut.ps1      # creates the desktop shortcut (.lnk) with the icon
├── domino.spec              # PyInstaller configuration
├── buildozer.spec           # Android packaging configuration
└── dist/
    └── Domino-AI.exe        # packaged Windows executable (optional)
```

---

## Installation

Requirements: **Python 3.10+** (tested on 3.14) and **pygame 2.5+**.

```bash
# from the project root
python -m venv .venv            # optional but recommended
.venv\Scripts\activate          # Windows
python -m pip install -r requirements.txt
```

On Linux/macOS the activation command is `source .venv/bin/activate`. The optional text-shaping packages (`arabic-reshaper`, `python-bidi`) are not needed to run the game.

---

## Running on Windows

All of these work from the project folder:

1. **From a terminal**

   ```powershell
   python main.py
   ```

2. **Desktop shortcut (recommended)** - double-click the `Domino-AI` shortcut on the desktop. It runs `launcher.pyw` with `pythonw` (no console window), with the project folder as working directory and `assets/icon.ico` as its icon.

   The shortcut is created with:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\create_shortcut.ps1
   ```

   The script resolves Python from `PATH` when it runs, so the shortcut points to the interpreter available on that machine.

3. **Console launcher** - double-click `Domino-AI.bat`. It locates Python, checks pygame and shows a readable error if something is missing.

4. **Packaged executable (optional)** - `dist\Domino-AI.exe` is a single-file build that bundles Python and its dependencies. It was verified to start on the machine where it was built; it has **not** been independently verified on another machine or a clean system without Python. Rebuild it with:

   ```powershell
   pyinstaller domino.spec
   ```

The window opens resizable; the layout adapts to any window size.

---

## Running on Android

The game is a pure pygame/SDL2 application, so it is packaged with **python-for-android via Buildozer** using the **SDL2 bootstrap** (`p4a.bootstrap = sdl2` in `buildozer.spec`) and the `pygame` recipe - the same Python code that runs on the desktop. Buildozer does not run on native Windows: use WSL (Ubuntu) or a Linux machine.

### Prerequisites (Ubuntu/WSL)

```bash
sudo apt update
sudo apt install -y git zip unzip openjdk-17-jdk python3-venv python3-pip \
    autoconf libtool pkg-config zlib1g-dev libncurses5-dev libncursesw5-dev \
    libtinfo6 cmake libffi-dev libssl-dev
```

Install Buildozer in a **dedicated virtual environment** instead of globally:

```bash
python3 -m venv ~/.venvs/buildozer
source ~/.venvs/buildozer/bin/activate
python -m pip install --upgrade pip
python -m pip install buildozer cython
```

If the python-for-android version used by the build asks for a specific Cython version, install exactly that version in the same environment.

### Build

```bash
# copy the project into the Linux home directory first (faster and avoids
# permission problems on /mnt and /media drives). Replace /path/to/Domino-AI
# with your checkout location; in WSL, wslpath 'E:\path\to\Domino-AI'
# prints the matching Linux path.
cp -r /path/to/Domino-AI ~/Domino-AI
cd ~/Domino-AI

buildozer -v android debug
```

The first build downloads the Android SDK/NDK (several GB) and takes a long time; later builds are incremental.

### Output

```text
bin/dominoai-1.0-arm64-v8a_armeabi-v7a-debug.apk
```

### Installing with adb (Android Platform Tools)

`adb` is not a Python package - it ships with **Android Platform Tools**:

- With Android Studio: install *SDK Platform-Tools* from the SDK Manager (they land in `<SDK>/platform-tools`).
- Without Android Studio: download *SDK Platform Tools* from <https://developer.android.com/tools/releases/platform-tools>, unzip it and add the folder to `PATH`.
- On WSL: the simplest option is the Windows `adb.exe` (callable from WSL when Windows platform-tools is on `PATH`); or `sudo apt install android-tools-adb`, but USB access from WSL itself additionally requires usbipd-win.

Verify that adb is available before installing:

```bash
adb version
adb devices    # the phone must appear as "device" (enable USB debugging)
```

Then install:

```bash
adb install -r bin/dominoai-1.0-arm64-v8a_armeabi-v7a-debug.apk
```

Or copy the APK to the phone and open it (allow installation from unknown sources).

### Android compatibility notes

`buildozer.spec` sets: package `org.dominoai.dominoai`, version 1.0, fullscreen, both orientations allowed, **no permissions** (the game is fully offline), SDL2 bootstrap, `requirements = python3, pygame`, target API 33, minimum API 24, NDK API 24 and NDK 28c.

These values were checked against the current python-for-android sources:

- **NDK and API levels** - p4a recommends NDK 28c, NDK API 24 and target API 33 (it only enforces NDK major version >= 25; 33 is marked as the highest target API tested with SDL2, minimum 30). Buildozer's default template hints at a higher target API, so higher values may work - but they are unverified for the SDL2 bootstrap here.
- **Python and pygame recipes** - the p4a `python3` recipe currently builds Python 3.14.2, while its `pygame` recipe still pins pygame 2.1.0 (last updated in 2021). The game only uses stable pygame 2 APIs, but whether the old recipe compiles against that Python is an upstream question that can only be answered by running the build. Open p4a issues report pygame packaging problems (#3405 runtime SIMD blitter crash, #3097 missing `_freetype`), so a first build may fail inside p4a itself - that would be a toolchain issue, not a problem in this project's code.
- **Release** - a Play Store release would need a higher target API and a signed AAB; this configuration produces a debug APK for sideloading.

> **Status:** configuration ready, **APK not built**. The APK could not be built in this environment (Windows; Buildozer requires Linux and no Android SDK/NDK is installed). Installation and touch behaviour on a physical device have **not** been verified.

---

## Controls

| Action | Desktop | Android |
| --- | --- | --- |
| Choose a menu entry / button | Left click | Tap |
| Select a hand tile | Left click | Tap |
| Choose which end to play on | Click the glowing left/right board slot | Tap the glowing slot |
| Draw from the boneyard | Click the boneyard (or `Space`) | Tap the boneyard |
| Back to the menu | `Esc` or the "Main menu" button | "Main menu" button or the Android back button |
| Confirm a hot-seat handover | Click "I'm ready" | Tap "I'm ready" |

No keyboard input is required on mobile.

---

## Responsive Design

All geometry comes from `gui/layout.py`, which computes positions from the real surface size - no screen resolution is hard-coded:

- `Layout` - shared metrics: portrait/landscape detection, a clamped UI scale derived from the short side of the screen, scaled fonts and rect helpers.
- `GameLayout` - table, board area, boneyard, hand, buttons and dialog panel. Landscape keeps the desktop arrangement; portrait reflows it vertically: a compact header (opponent, scores, turn), a large board area, the boneyard as a horizontal strip and the hand pinned to the bottom for thumb reach.
- `MenuLayout` - button stacks, the target-score grid (5 / 3 / 2 columns depending on width) and the rules panel.

Text is scaled by the layout and additionally shrinks to fit its container (`theme.fit_font_size` / `draw_text_fit`), and long paragraphs are wrapped (`theme.wrap_text`). Domino tiles on the board are drawn as large as the table allows and shrink only when the chain needs the space; hand tiles overlap-shrink when a hand grows beyond the available width.

On window resize or Android rotation the display surface is re-read, both screens rebuild their layout, and the running match state is kept (`Game_Screen.resize` never restarts a game).

---

## Testing

```bash
python -m unittest discover -s tests -v
```

65 tests cover:

- `tests/test_game.py` - deck, distribution, legal moves, drawing, winner detection, blocked/tie deadlocks, opening rules, target score.
- `tests/test_ai.py` - agent configuration, heuristic scoring, Minimax simulation (no mutation of real state), imperfect-information guarantees.
- `tests/test_gui.py` - menu navigation, rendering, complete rounds and matches through the real `Game_Manager`/`Game_Screen`, adaptive board layout.
- `tests/test_responsive.py` - layouts at 360x800, 390x844, 412x915, 800x1280, 1280x720 and 1920x1080, touch-event conversion, resize keeping state, resource paths independent of the working directory.

The GUI tests run headless with the SDL dummy video driver, so no display is needed.

> **Known pre-existing failure:** `test_gui.Test_GUI.test_round_rules` is seed-dependent - with its fixed seed the dealt opening position can have no legal move for the first player, which the test does not expect. It fails the same way before and after the responsive changes and is unrelated to them.

---

## Troubleshooting

- **`ModuleNotFoundError: No module named 'pygame'`** - install the dependencies for the Python you are actually running: `python -m pip install -r requirements.txt`.
- **Wrong Python environment** - `python --version` and `python -c "import pygame"` should succeed in the same terminal. In VS Code, pick the same interpreter the shortcut uses.
- **The shortcut does nothing** - run `create_shortcut.ps1` again; it resolves the current Python. Errors from `launcher.pyw` appear in a dialog and are also written to `domino_launcher.log`.
- **Missing assets / fonts look generic** - this is expected without custom fonts: the game falls back to system fonts. Drop a `.ttf`/`.otf` into `assets/fonts/` to use it.
- **Running from another folder** - both `python main.py` and the launcher are working-directory independent (`resources.py` resolves paths from the application location). If you get import errors you are probably running a copied file outside the project.
- **Android build fails** - buildozer needs a Linux environment (WSL), OpenJDK 17 and enough disk space for the SDK/NDK; run the first build with `-v` to see the actual error. Do not use Java 21+ toolchains with older Gradle versions.
- **Touch does nothing on Android** - taps are converted from SDL `FINGER` events; make sure `SDL_TOUCH_MOUSE_EVENTS` was not re-enabled by the environment (the game disables it at startup to avoid double handling).

---

## Future Improvements

- Additional AI difficulty levels (the text catalogue already has Easy/Expert labels, but only Medium and Hard are implemented).
- Sound effects and music.
- Animated tile placement beyond the current slide animation.
- Persistent match statistics and saved games.
- Verification and testing on physical Android devices, plus a signed release APK.
- A scrollable board mode for extremely long chains on very small screens.

---

## License

No license file is provided in this repository. Unless the author adds one, the code stays under the default copyright (all rights reserved) - it is not claimed to be open source under any particular license.
