"""Entry point of the Egyptian Domino game.  Run:  python main.py"""

import os
import sys

# SDL emulates mouse events from touches by default.  The GUI converts
# FINGER events itself (see gui/touch.py), so the emulation is disabled to
# avoid every tap being handled twice on Android.
os.environ.setdefault("SDL_TOUCH_MOUSE_EVENTS", "0")

import pygame

from game.game_manager import Game_Manager
from gui.game_screen import Game_Screen
from gui.menu import Main_Menu
from gui.theme import HEIGHT, WIDTH
from gui.touch import is_android

FPS = 60


def initialize_pygame():
    """Initialise pygame and create a window sized to the real display.

    On Android the game runs fullscreen on the device display; on desktop it
    opens a resizable window no larger than the 1280x720 reference design
    (the responsive layout then adapts to whatever size the window gets).
    """
    pygame.init()
    pygame.display.set_caption("Domino - Egyptian Edition | ALPANA ELAFDAL")
    if is_android():
        screen = pygame.display.set_mode((0, 0), pygame.FULLSCREEN)
    else:
        try:
            info = pygame.display.Info()
            width = min(WIDTH, max(360, info.current_w - 80))
            height = min(HEIGHT, max(240, info.current_h - 120))
            screen = pygame.display.set_mode((width, height), pygame.RESIZABLE)
        except pygame.error:  # very old drivers
            screen = pygame.display.set_mode((WIDTH, HEIGHT))
    return screen, pygame.time.Clock()


def create_game(mode, difficulty=None, screen=None, target_score=151):
    """Create a new game (Game_Manager + Game_Screen) for the selected mode.
    `target_score` is the total score the match is played to (classic: 151,
    or 80/120/150/180 chosen in the menu)."""
    manager = Game_Manager(game_mode=mode, difficulty=difficulty or "medium",
                            target_score=target_score)
    return Game_Screen(screen, manager)


def resize_app(app, surface):
    """Rebuild both screens for a new display size (window resize / rotation).
    The running game state is kept: resizing never restarts the match."""
    app["screen"] = surface
    app["menu"].resize(surface)
    if app["game"] is not None:
        app["game"].resize(surface)


def sync_display(app):
    """Follow window resizes and Android orientation changes."""
    surface = pygame.display.get_surface()
    if surface is None:
        return
    if surface is not app["screen"] or surface.get_size() != app["screen"].get_size():
        resize_app(app, surface)


def handle_events(app):
    """Process application events. Returns False when the program should quit."""
    for event in pygame.event.get():
        if event.type == pygame.QUIT:
            return False
        if event.type == pygame.VIDEORESIZE:
            # Keep the display surface in sync with the resized window.  On
            # Android the (fullscreen) surface is managed by SDL itself.
            if not is_android():
                pygame.display.set_mode(event.size, pygame.RESIZABLE)
            sync_display(app)
            continue
        if app["view"] == "menu":
            app["menu"].handle_events(event)
        else:
            app["game"].handle_events(event)
    return True


def run_game():
    """Main application loop: menu <-> game."""
    screen, clock = initialize_pygame()
    app = {"view": "menu", "menu": Main_Menu(screen), "game": None, "screen": screen}
    running = True
    while running:
        running = handle_events(app)
        sync_display(app)

        if app["view"] == "menu":
            choice = app["menu"].get_selected_mode()
            if choice:
                if choice["mode"] == "exit":
                    break
                app["game"] = create_game(choice["mode"], choice["difficulty"], app["screen"],
                                           choice.get("target_score", 151))
                app["view"] = "game"
                app["menu"].reset()
            else:
                app["menu"].draw()
        else:
            game = app["game"]
            game.update()
            game.draw()
            if game.exit_to_menu:
                app["view"], app["game"] = "menu", None
        pygame.display.flip()
        clock.tick(FPS)
    pygame.quit()
    sys.exit()


if __name__ == "__main__":
    run_game()
