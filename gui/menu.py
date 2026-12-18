"""Start screen, main menu, difficulty selection, target-score selection and rules screen."""
import pygame

from gui import theme
from gui.components import Button, draw_panel
from gui.layout import MenuLayout
from gui.theme import (
    GOLD,
    IVORY,
    SAND,
    draw_eye_of_horus,
    draw_frieze,
    draw_pyramids_scene,
    draw_text,
    draw_text_fit,
)
from gui.touch import normalize_touch_event

LEVELS = ["medium", "hard"]
# Total score of the match. 151 = classic dominoes; the other values are
# selectable in the menu (quick match to marathon).
TARGET_SCORES = [80, 120, 150, 151, 180]


class Main_Menu:
    """Screens: splash (Start) -> main menu -> difficulty (Player vs AI only)
    -> target score -> game. Rules screen from the main menu.

    get_selected_mode() returns
        {"mode": "pve"|"pvp"|"exit", "difficulty": str|None,
         "target_score": 80|120|150|151|180}

    The layout is recomputed from the real screen size (see gui/layout.py),
    so the menu also works on phone screens in both orientations.
    """

    def __init__(self, screen):
        self.state = "splash"
        self.selected = None          # set once mode + target score are chosen
        self._pending = None           # mode/difficulty chosen while the target screen is open
        self._target_keys = {f"target_{s}": s for s in TARGET_SCORES}
        self.layout = None
        self.background = None
        self.buttons = {}
        self.resize(screen)

    # ------------------------------------------------------------- layout
    def resize(self, surface):
        """Recompute the whole menu for the current screen size (also on rotation)."""
        self.screen = surface
        self.layout = MenuLayout(surface.get_size())
        self.background = pygame.Surface(surface.get_size())
        draw_pyramids_scene(self.background)
        self._build_buttons()

    def _build_buttons(self):
        m = self.layout
        self.buttons = {
            "splash": [Button(*rect, "start", "start") for rect in m.splash_buttons()],
            "main": [Button(*rect, key, key) for rect, key in
                     zip(m.main_buttons(), ("pve", "pvp", "rules", "exit"))],
            "difficulty": [Button(*rect, lvl, lvl) for rect, lvl in
                           zip(m.difficulty_buttons(), LEVELS)]
                          + [Button(*m.back_button(), "back", "back")],
            "target": [Button(*rect, str(score), f"target_{score}") for rect, score in
                       zip(m.target_grid(), TARGET_SCORES)]
                      + [Button(*m.back_button(), "back", "back")],
            "rules": [Button(*m.back_button(), "back", "back")],
        }

    # --------------------------------------------------------------- draw
    def draw(self):
        m = self.layout
        self.screen.blit(self.background, (0, 0))
        draw_frieze(self.screen, pygame.Rect(0, 0, m.w, m.frieze_h))
        draw_frieze(self.screen, pygame.Rect(0, m.h - m.frieze_h, m.w, m.frieze_h))

        if self.state in ("splash", "main"):
            eye_y, title_y, subtitle_y = m.title_positions()
            draw_eye_of_horus(self.screen, m.w // 2, eye_y, m.eye_width())
            draw_text_fit(self.screen, theme.tr("title"), (m.w // 2, title_y),
                          m.w - 2 * m.margin, m.title_size, GOLD, bold=True, title=True)
            draw_text_fit(self.screen, theme.tr("subtitle"), (m.w // 2, subtitle_y),
                          m.w - 2 * m.margin, max(16, int(m.title_size * 0.34)),
                          IVORY, title=True)
        elif self.state == "difficulty":
            draw_text_fit(self.screen, theme.tr("choose_level"),
                          (m.w // 2, m.heading_y), m.w - 2 * m.margin,
                          m.heading_size, GOLD, bold=True, title=True)
        elif self.state == "target":
            draw_text_fit(self.screen, theme.tr("choose_target"),
                          (m.w // 2, m.heading_y), m.w - 2 * m.margin,
                          m.heading_size, GOLD, bold=True, title=True)
            draw_text_fit(self.screen, theme.tr("target_help"), m.target_help_pos(),
                          m.w - 2 * m.margin, m.font(24), SAND)
        elif self.state == "rules":
            draw_text_fit(self.screen, theme.tr("rules"),
                          (m.w // 2, m.heading_y), m.w - 2 * m.margin,
                          m.heading_size, GOLD, bold=True, title=True)

        if self.state == "rules":
            self._draw_rules()
        elif self.state == "target":
            for rect, score in zip(m.target_grid(), TARGET_SCORES):
                draw_text_fit(self.screen, theme.tr(f"t{score}_d"),
                              (rect.centerx, rect.bottom + m.font(12)),
                              rect.width + m.font(18), m.font(20), SAND, bold=True,
                              minimum=10)

        for button in self.buttons[self.state]:
            button.draw(self.screen)

    def _draw_rules(self):
        """Rules text wrapped inside the panel; the font shrinks until it fits."""
        m = self.layout
        panel = m.rules_panel()
        draw_panel(self.screen, panel)
        pad = max(10, m.font(16))
        items = theme.tr("rules_text")
        width = panel.width - 2 * pad
        # Start from a comfortable size and shrink only when the panel is
        # too small; on phones this still gives readable text.
        size = max(m.font(26), 17)
        minimum = max(10, m.font(12))
        while True:
            blocks = [theme.wrap_text(item, size, width) for item in items]
            line_h = int(size * 1.32)
            para_gap = int(size * 0.4)
            total = sum(len(b) for b in blocks) * line_h + (len(blocks) - 1) * para_gap
            if total <= panel.height - 2 * pad or size <= minimum:
                break
            size -= 1
        y = panel.centery - total // 2 + line_h // 2
        for block in blocks:
            for line in block:
                draw_text_fit(self.screen, line, (panel.centerx, y), width, size,
                              IVORY, shadow=False, minimum=minimum)
                y += line_h
            y += para_gap

    # ------------------------------------------------------------- events
    def handle_events(self, event):
        # Android taps arrive as FINGER events: reuse the mouse handlers.
        event = normalize_touch_event(event, self.screen.get_size())
        for button in self.buttons[self.state]:
            if not button.handle_event(event):
                continue
            key = button.key
            if key == "start":
                self.state = "main"
            elif key == "pve":
                self.state = "difficulty"
            elif key == "pvp":
                self._pending = {"mode": "pvp", "difficulty": None}
                self.state = "target"
            elif key == "rules":
                self.state = "rules"
            elif key == "exit":
                self.selected = {"mode": "exit", "difficulty": None}
            elif key == "back":
                if self.state == "target" and self._pending:
                    self.state = "difficulty" if self._pending["mode"] == "pve" else "main"
                else:
                    self.state = "main"
            elif key in LEVELS:
                self._pending = {"mode": "pve", "difficulty": key}
                self.state = "target"
            elif key in self._target_keys:
                self.selected = dict(self._pending or {},
                                     target_score=self._target_keys[key])
            break

    def get_selected_mode(self):
        """Return the chosen mode dict once the player decided, else None.
        Keys: mode, difficulty (None in pvp), target_score."""
        return self.selected

    def reset(self):
        self.selected = None
        self._pending = None
        self.state = "main"
