"""Generate Python/Dart parity fixtures from the authoritative Python code.

Run from the repository root:

    python mobile/domino_ai/tool/generate_parity_fixtures.py

Writes ``mobile/domino_ai/test/fixtures/parity.json``. The Dart tests consume
the checked-in JSON, so CI never needs Python. Regenerate after changing the
Python engine/AI/layout.
"""
import json
import os
import sys
from pathlib import Path

os.environ.setdefault("SDL_VIDEODRIVER", "dummy")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "test" / "fixtures" / "parity.json"
# The Python reference lives at the repository root (two levels up).
sys.path.insert(0, str(HERE.parents[2]))

import pygame  # noqa: E402

from ai.heuristic import Domino_Heuristic  # noqa: E402
from game.domino import Domino_Tile  # noqa: E402
from gui.layout import GameLayout, MenuLayout  # noqa: E402


def tile(t):
    return [t.Left, t.Right]


def rect(r):
    return [r.x, r.y, r.w, r.h]


def main():
    pygame.init()
    h = Domino_Heuristic()

    # --- heuristic / greedy scenario (fixed, RNG-free) ---
    ai_hand = [Domino_Tile(6, 6), Domino_Tile(6, 1), Domino_Tile(3, 4), Domino_Tile(1, 3)]
    state = {"ai_hand": ai_hand, "left_end": 6, "right_end": 4, "board": []}
    moves = [
        (Domino_Tile(6, 6), "Left"),
        (Domino_Tile(6, 1), "Left"),
        (Domino_Tile(3, 4), "Right"),
        (Domino_Tile(1, 3), "Left"),
    ]
    scored = [
        {
            "tile": tile(t),
            "side": s,
            "score": h.evaluate_move(state, (t, s)),
            "open_ends": list(h.evaluate_open_ends(state, (t, s))),
        }
        for t, s in moves
    ]
    best_tile, best_side, best_score = h.greedy_Best_First_Search(state, moves)
    availability = h.calculate_move_availability(ai_hand, 6, 4)

    # --- layout snapshots ---
    layouts = {}
    for name, size in [
        ("desktop_landscape", (1280, 720)),
        ("phone_portrait", (390, 844)),
        ("tablet_portrait", (800, 1280)),
    ]:
        g = GameLayout(size)
        m = MenuLayout(size)
        layouts[name] = {
            "size": list(size),
            "game": {
                "frieze_h": g.frieze_h,
                "margin": g.margin,
                "table": rect(g.table),
                "play_area": rect(g.play_area),
                "boneyard": rect(g.boneyard),
                "hand_y": g.hand_y,
                "hand_short": g.hand_short,
                "tile_max": g.tile_max,
                "tile_min": g.tile_min,
            },
            "menu": {
                "button_w": m.button_w,
                "button_h": m.button_h,
                "title_size": m.title_size,
                "target_grid": [rect(r) for r in m.target_grid()],
            },
        }

    data = {
        "heuristic": {
            "ai_hand": [tile(t) for t in ai_hand],
            "left_end": 6,
            "right_end": 4,
            "scored_moves": scored,
            "best": {"tile": tile(best_tile), "side": best_side, "score": best_score},
            "availability": list(availability),
        },
        "layouts": layouts,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
