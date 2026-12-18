"""Kivy application: screen manager, navigation and Android back button."""
from kivy.app import App
from kivy.core.window import Window
from kivy.uix.screenmanager import FadeTransition, ScreenManager

from .game_screen import GameScreen
from .menu_screen import MenuScreen
from .palette import LAPIS_DARK, rgba

# Kivy maps the Android hardware back button to ESC (key code 27).
BACK_KEYS = (27,)


class DominoApp(App):
    """Entry point of the Android (Kivy) version of Domino-AI."""

    def build(self):
        self.title = "Domino-AI"
        Window.clearcolor = rgba(LAPIS_DARK)
        Window.bind(on_keyboard=self._on_key)
        self.sm = ScreenManager(transition=FadeTransition(duration=0.12))
        self.menu = MenuScreen(self, name="menu")
        self.game = GameScreen(self, name="game")
        self.sm.add_widget(self.menu)
        self.sm.add_widget(self.game)
        return self.sm

    def start_game(self, mode, difficulty=None, target=151):
        self.game.start_new(mode, difficulty, target)
        self.sm.current = "game"

    def go_menu(self):
        if self.sm.current == "game":
            self.game.close_modals()
        self.sm.current = "menu"
        self.menu.show_main()

    def _on_key(self, window, key, scancode, codepoint, modifier):
        """Android back button: leave the game / go back inside the menu."""
        if key not in BACK_KEYS:
            return False
        if self.sm.current == "game":
            self.go_menu()
            return True
        if self.menu.state != "main":
            self.menu.go_back()
            return True
        return False
