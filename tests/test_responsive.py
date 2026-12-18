"""Responsive layout tests.

Every screen must reflow to every supported size - phone portrait,
tablet portrait, desktop landscape - without elements leaving the screen,
overlapping or becoming unusably small.  Rendering runs on the SDL dummy
driver, so no physical display is needed.
"""
import os

os.environ.setdefault("SDL_VIDEODRIVER", "dummy")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")

import unittest

import pygame

from game.game_manager import Game_Manager
from gui import theme
from gui.game_screen import Game_Screen
from gui.layout import GameLayout
from gui.menu import Main_Menu
from gui.touch import normalize_touch_event
import resources

SIZES = [(360, 800), (390, 844), (412, 915), (800, 1280), (1280, 720), (1920, 1080)]
MENU_STATES = ("splash", "main", "difficulty", "target", "rules")


def setUpModule():
    pygame.init()
    # Other suites may have quit pygame before us: cached fonts are dead.
    theme.reset_font_cache()


def tearDownModule():
    pygame.quit()


class Test_Responsive_Layout(unittest.TestCase):
    @staticmethod
    def _screen(size):
        return pygame.display.set_mode(size)

    def test_game_regions_are_inside_the_screen(self):
        for size in SIZES:
            lay = GameLayout(size)
            bounds = pygame.Rect(0, 0, *size)
            self.assertTrue(bounds.contains(lay.table), (size, "table"))
            self.assertTrue(lay.table.contains(lay.play_area), (size, "play area"))
            self.assertTrue(bounds.contains(lay.boneyard), (size, "boneyard"))
            self.assertLessEqual(lay.boneyard.bottom, lay.shelf_y, (size, "boneyard/shelf"))
            for name in ("menu_button", "again_button", "menu_button_big",
                         "ready_button", "winner_panel"):
                self.assertTrue(bounds.contains(getattr(lay, name)), (size, name))
            self.assertGreaterEqual(lay.tile_max, lay.tile_min + 4, size)

    def test_game_buttons_do_not_overlap(self):
        for size in SIZES:
            lay = GameLayout(size)
            self.assertFalse(lay.again_button.colliderect(lay.menu_button_big), size)
            self.assertFalse(lay.ready_button.colliderect(lay.menu_button), size)
            self.assertFalse(lay.menu_button.colliderect(lay.winner_panel), size)

    def test_touch_targets_are_large_enough(self):
        for size in SIZES:
            lay = GameLayout(size)
            for name in ("menu_button", "again_button", "menu_button_big", "ready_button"):
                rect = getattr(lay, name)
                self.assertGreaterEqual(rect.height, 40, (size, name))
                self.assertGreaterEqual(rect.width, 70, (size, name))

    def test_menu_buttons_inside_and_separate(self):
        for size in SIZES:
            screen = self._screen(size)
            menu = Main_Menu(screen)
            bounds = screen.get_rect()
            for state in MENU_STATES:
                menu.state = state
                rects = [button.rect for button in menu.buttons[state]]
                self.assertTrue(rects, (size, state))
                for rect in rects:
                    self.assertTrue(bounds.contains(rect), (size, state, rect))
                for i, first in enumerate(rects):
                    for second in rects[i + 1:]:
                        self.assertFalse(first.colliderect(second),
                                         (size, state, first, second))

    def test_every_screen_renders_at_every_size(self):
        for size in SIZES:
            screen = self._screen(size)
            menu = Main_Menu(screen)
            for state in MENU_STATES:
                menu.state = state
                menu.draw()

            game = Game_Screen(screen, Game_Manager("pve", "medium"))
            game.draw()

            game = Game_Screen(screen, Game_Manager("pvp"))
            game.handover = False
            game.draw()
            bounds = screen.get_rect()
            for _, rect in game.hand_rects:
                self.assertTrue(bounds.contains(rect), (size, rect))
                self.assertGreaterEqual(rect.top, game.layout.shelf_y, (size, rect))

    def test_board_tiles_fit_the_table_at_every_size(self):
        for size in SIZES:
            screen = self._screen(size)
            manager = Game_Manager("pvp")
            game = Game_Screen(screen, manager)
            for _ in range(20):
                if manager.is_game_over():
                    break
                player = manager.get_current_player()
                legal = manager.engine.get_legal_moves(player)
                if legal:
                    manager.apply_action(("play", legal[0][0], legal[0][1]))
                elif manager.engine.can_draw(player):
                    manager.apply_action(("draw",))
                else:
                    manager.apply_action(("pass",))
            placed, slots = game._layout_board()
            self.assertEqual(len(placed), manager.engine.board.get_board_size(), size)
            for rect, _, _ in placed:
                self.assertTrue(game.play_area.contains(rect), (size, rect))
            for rect in slots.values():
                self.assertTrue(game.play_area.contains(rect), (size, rect))

    def test_resize_keeps_the_game_state(self):
        screen = self._screen((1280, 720))
        manager = Game_Manager("pvp")
        game = Game_Screen(screen, manager)
        board_before = manager.engine.board.get_board_size()
        scores_before = dict(manager.scores)
        for size in SIZES:
            game.resize(self._screen(size))
            self.assertEqual((game.w, game.h), size)
            self.assertEqual(manager.engine.board.get_board_size(), board_before)
            self.assertEqual(manager.scores, scores_before)
            game.draw()


class Test_Touch_Input(unittest.TestCase):
    def test_finger_events_become_mouse_events(self):
        size = (400, 800)
        down = pygame.event.Event(pygame.FINGERDOWN, {"x": 0.5, "y": 0.25})
        mouse = normalize_touch_event(down, size)
        self.assertEqual(mouse.type, pygame.MOUSEBUTTONDOWN)
        self.assertEqual(mouse.button, 1)
        self.assertEqual(mouse.pos, (200, 200))

        up = normalize_touch_event(
            pygame.event.Event(pygame.FINGERUP, {"x": 0.1, "y": 0.1}), size)
        self.assertEqual(up.type, pygame.MOUSEBUTTONUP)

        motion = normalize_touch_event(
            pygame.event.Event(pygame.FINGERMOTION, {"x": 1.0, "y": 1.0}), size)
        self.assertEqual(motion.type, pygame.MOUSEMOTION)
        self.assertEqual(motion.pos, (400, 800))

    def test_mouse_events_pass_through_unchanged(self):
        event = pygame.event.Event(pygame.MOUSEBUTTONDOWN, {"button": 1, "pos": (5, 5)})
        self.assertIs(normalize_touch_event(event, (100, 100)), event)

    def test_touch_tap_selects_a_menu_button(self):
        screen = pygame.display.set_mode((1280, 720))
        menu = Main_Menu(screen)
        start = menu.buttons["splash"][0].rect
        tap = pygame.event.Event(pygame.FINGERDOWN, {
            "x": start.centerx / 1280.0, "y": start.centery / 720.0,
        })
        menu.handle_events(tap)
        self.assertEqual(menu.state, "main")


class Test_Resource_Paths(unittest.TestCase):
    def test_resources_are_absolute_and_independent_of_the_working_directory(self):
        path = resources.resource_path("main.py")
        self.assertTrue(os.path.isabs(path))
        self.assertTrue(os.path.exists(path))
        cwd = os.getcwd()
        try:
            os.chdir(os.path.dirname(os.path.dirname(path)))
            self.assertEqual(resources.resource_path("main.py"), path)
        finally:
            os.chdir(cwd)


if __name__ == "__main__":
    unittest.main()
