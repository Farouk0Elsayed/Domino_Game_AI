"""Android (Kivy) adapter tests: pure view-model logic and package staging.

No Kivy is needed: domino_kivy/view_model.py has no Kivy imports, so these
tests run on the Windows desktop like the rest of the suite.
"""
import importlib.util
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

from game.game_manager import Game_Manager  # noqa: E402


def _load_view_model():
    """Load domino_kivy/view_model.py by path (no sys.path side effects)."""
    path = ROOT / "android" / "domino_kivy" / "view_model.py"
    spec = importlib.util.spec_from_file_location("android_view_model", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


view_model = _load_view_model()


class Test_Android_View_Model(unittest.TestCase):
    def setUp(self):
        self.gm = Game_Manager("pve", "medium")
        self.gm.start()

    def test_hand_shows_the_human_tiles(self):
        self.assertEqual(
            [t.get_value() for t in view_model.hand(self.gm)],
            [t.get_value() for t in self.gm.players[0].get_hand()],
        )

    def test_board_row_matches_the_engine(self):
        row = view_model.board_row(self.gm)
        tiles = self.gm.engine.board.get_tiles()
        self.assertEqual(len(row), len(tiles))
        for (first, second, horizontal), tile in zip(row, tiles):
            self.assertEqual((first, second), tile.get_value())
            self.assertEqual(horizontal, not tile.is_double())

    def test_ends_match_the_engine(self):
        self.assertEqual(
            view_model.ends(self.gm),
            (self.gm.engine.board.get_left_end(),
             self.gm.engine.board.get_right_end()),
        )

    def test_status_text_is_never_empty(self):
        self.assertTrue(view_model.status_text(self.gm))

    def test_draw_and_pass_only_without_a_legal_move(self):
        player = self.gm.get_current_player()
        if self.gm.engine.get_legal_moves(player):
            self.assertFalse(view_model.can_draw(self.gm))
            self.assertFalse(view_model.must_pass(self.gm))

    def test_score_line_lists_both_players(self):
        line = view_model.score_line(self.gm)
        self.assertIn("You", line)
        self.assertIn("AI", line)


class Test_Android_Staging(unittest.TestCase):
    def test_staging_contains_the_android_package(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "staging"
            subprocess.run(
                [sys.executable, str(ROOT / "tools" / "stage_android.py"),
                 "--output", str(out)],
                check=True, capture_output=True, text=True, cwd=ROOT,
            )
            for rel in ("main.py", "buildozer.spec", "domino_kivy/app.py",
                        "domino_kivy/game_screen.py", "game/game_manager.py",
                        "ai/MinMax.py", "assets/icon.png"):
                self.assertTrue((out / rel).is_file(), rel)
            spec = (out / "buildozer.spec").read_text(encoding="utf-8")
            self.assertIn("requirements = python3, kivy", spec)
            self.assertIn("p4a.bootstrap = sdl2", spec)


if __name__ == "__main__":
    unittest.main()
