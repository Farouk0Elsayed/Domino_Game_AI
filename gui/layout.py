"""Centralised responsive layout for the whole Domino-AI interface.

Every screen derives its geometry from this module instead of hard-coding
coordinates, so the same code adapts to a desktop window, a phone in
portrait or a phone in landscape:

- ``Layout``      - shared metrics (scale factors, font scaling, helpers).
- ``GameLayout``  - table, board area, boneyard, hand, buttons of a game.
- ``MenuLayout``  - buttons/panels of every menu screen.

The 1280x720 reference size reproduces the original desktop design
exactly, so existing behaviour is preserved while every other size is
computed from the real screen dimensions.
"""
import pygame

REF_W, REF_H = 1280, 720


def clamp(value, low, high):
    """Limit ``value`` to the ``[low, high]`` range."""
    return max(low, min(high, value))


class Layout:
    """Responsive metrics shared by every screen."""

    def __init__(self, size):
        self.size = (max(1, int(size[0])), max(1, int(size[1])))
        self.w, self.h = self.size
        self.portrait = self.h > self.w
        self.compact = min(self.w, self.h) < 520
        # Text/UI scale from the short side: 1.0 at the 1280x720 reference,
        # clamped so text stays readable on phones and sane on 4K screens.
        self.ui = clamp(min(self.w, self.h) / float(REF_H), 0.5, 2.0)
        self.sx = self.w / float(REF_W)
        self.sy = self.h / float(REF_H)

    def font(self, base, minimum=10):
        """Scaled font size, never below ``minimum``."""
        return max(minimum, int(round(base * self.ui)))

    def scaled(self, rect):
        """Scale a reference (1280x720) rect to the current screen."""
        x, y, w, h = rect
        return pygame.Rect(
            int(round(x * self.sx)),
            int(round(y * self.sy)),
            max(1, int(round(w * self.sx))),
            max(1, int(round(h * self.sy))),
        )

    def scaled_point(self, x, y):
        return int(round(x * self.sx)), int(round(y * self.sy))

    def centered(self, y, width, height):
        """A rect of the given size, horizontally centred at ``y``."""
        return pygame.Rect((self.w - width) // 2, y, width, height)


class GameLayout(Layout):
    """Geometry of the game screen (table, board, boneyard, hand, buttons).

    Landscape keeps the desktop arrangement of the original design;
    portrait reflows it vertically so the board gets the full width of a
    phone and the hand stays at the bottom (thumb reach).
    """

    def __init__(self, size):
        super().__init__(size)
        if self.portrait:
            self._build_portrait()
        else:
            self._build_landscape()

        if self.portrait:
            # The board may use the full width of a phone: start the search
            # from a size proportional to the play area (it shrinks on demand).
            self.tile_max = clamp(int(min(self.play_area.w, self.play_area.h) * 0.30), 44, 150)
            self.tile_min = clamp(int(self.tile_max * 0.10), 12, 24)
        else:
            k = clamp(min(self.sx, self.sy), 0.2, 2.2)
            self.tile_max = clamp(int(round(110 * k)), 44, 170)
            self.tile_min = clamp(int(round(44 * k)), 12, 80)
        self.tile_step = max(2, int(round(self.tile_max * 0.036)))
        self.hand_gap = max(4, int(round(10 * self.ui)))

    # ---------------------------------------------------------- landscape
    def _build_landscape(self):
        self.frieze_h = max(26, int(round(44 * self.sy)))
        self.margin = int(round(40 * self.sx))
        self.table = self.scaled((40, 150, 1060, 388))
        self.play_area = self.scaled((70, 160, 1000, 368))
        self.boneyard = self.scaled((1112, 150, 138, 388))
        self.shelf_y = int(round(545 * self.sy))
        self.hand_y = int(round(570 * self.sy))
        self.hand_short = clamp(int(round(52 * self.ui)), 26, 84)
        self.hand_max_width = self.w - int(round(120 * self.sx))
        self.hand_label = self.scaled_point(50, 556)
        self.opp_short = clamp(int(round(26 * self.ui)), 12, 44)
        self.opp_row_y = int(round(52 * self.sy))
        self.opp_text = self.scaled_point(50, 62)
        self.opp_level = self.scaled_point(50, 90)
        self.turn_pos = (self.w // 2, int(round(134 * self.sy)))
        self.menu_button = pygame.Rect(
            self.w - int(round(126 * self.sx)),
            int(round(5 * self.sy)),
            max(72, int(round(112 * self.sx))),
            max(44, int(round(34 * self.sy))),
        )
        # The score block never hides behind the menu button on tiny windows.
        scores_y = max(int(round(86 * self.sy)), self.menu_button.bottom + 6)
        self.scores_pos = (self.w - int(round(30 * self.sx)), scores_y)
        self.score2_pos = (self.w - int(round(30 * self.sx)), scores_y + int(round(24 * self.sy)))
        self.target_pos = (self.w - int(round(30 * self.sx)), scores_y + int(round(48 * self.sy)))
        self.menu_button = pygame.Rect(
            self.w - int(round(126 * self.sx)),
            int(round(5 * self.sy)),
            max(72, int(round(112 * self.sx))),
            max(44, int(round(34 * self.sy))),
        )
        self._finish_buttons(self.scaled((240, 170, 800, 400)))
        self.ready_button = self.scaled((510, 430, 260, 64))
        self.handover_friezes = [
            pygame.Rect(0, int(round(240 * self.sy)), self.w, max(20, int(round(50 * self.sy)))),
            pygame.Rect(0, int(round(560 * self.sy)), self.w, max(20, int(round(50 * self.sy)))),
        ]
        self.handover_text = (self.w // 2, int(round(360 * self.sy)))

    # ----------------------------------------------------------- portrait
    def _build_portrait(self):
        self.frieze_h = clamp(int(round(44 * self.ui)), 44, 64)
        self.margin = clamp(int(round(self.w * 0.035)), 8, 40)
        # Opponent tiles are shown as a text count in portrait (no room
        # for the backs row); the information is identical.
        self.opp_short = clamp(int(round(18 * self.ui)), 10, 28)
        text_line = self.font(24)
        turn_line = self.font(30)
        self.header_h = self.frieze_h + 2 * text_line + turn_line + self.font(8)
        btn_h = clamp(self.frieze_h - 4, 40, 60)
        btn_w = clamp(int(self.w * 0.22), 64, 160)
        self.menu_button = pygame.Rect(
            self.w - self.margin - btn_w, (self.frieze_h - btn_h) // 2, btn_w, btn_h
        )
        self.opp_row_y = self.frieze_h
        self.opp_text = (self.margin, self.frieze_h + text_line // 2)
        self.opp_level = (self.margin, self.frieze_h + text_line + text_line // 2)
        self.scores_pos = (self.w - self.margin, self.frieze_h + text_line // 2)
        self.target_pos = (self.w - self.margin, self.frieze_h + text_line + text_line // 2)
        self.turn_pos = (self.w // 2, self.header_h - turn_line // 2 - 2)

        # The hand sits at the bottom of the screen (thumb reach); the
        # board takes all the space left above boneyard and hand.
        self.hand_short = clamp(int(round(self.w / 9.5)), 26, 64)
        bottom_margin = clamp(int(round(self.h * 0.03)), 8, 36)
        self.hand_y = self.h - bottom_margin - self.hand_short * 2
        self.hand_max_width = self.w - 2 * self.margin
        self.hand_label = (self.margin, self.hand_y - self.font(16))
        self.shelf_y = self.hand_label[1] - self.font(8)

        boneyard_h = clamp(int(round(self.h * 0.09)), 52, 120)
        gap = clamp(int(round(self.h * 0.012)), 4, 18)
        self.boneyard = pygame.Rect(
            self.margin, self.shelf_y - gap - boneyard_h,
            self.w - 2 * self.margin, boneyard_h,
        )
        table_top = self.header_h
        table_bottom = self.boneyard.top - gap
        self.table = pygame.Rect(
            self.margin, table_top, self.w - 2 * self.margin,
            max(80, table_bottom - table_top),
        )
        pad_x = max(6, int(self.table.w * 0.03))
        pad_y = max(6, int(self.table.h * 0.03))
        self.play_area = self.table.inflate(-2 * pad_x, -2 * pad_y)

        panel = pygame.Rect(
            self.margin, int(self.h * 0.18),
            self.w - 2 * self.margin, int(self.h * 0.58),
        )
        self._finish_buttons(panel)
        self.ready_button = pygame.Rect(
            self.margin * 3, int(self.h * 0.55),
            self.w - 6 * self.margin, max(48, self.font(64)),
        )
        self.handover_friezes = [
            pygame.Rect(0, int(self.h * 0.30), self.w, clamp(int(36 * self.ui), 20, 50)),
            pygame.Rect(0, int(self.h * 0.68), self.w, clamp(int(36 * self.ui), 20, 50)),
        ]
        self.handover_text = (self.w // 2, int(self.h * 0.46))

    # ------------------------------------------------- shared computations
    def _finish_buttons(self, panel):
        """Buttons of the round-over / match-over dialog inside ``panel``."""
        self.winner_panel = panel
        btn_w = max(110, int(panel.w * 0.2875))
        btn_h = max(44, int(round(58 * self.ui)))
        gap = max(12, int(panel.w * 0.05))
        total = 2 * btn_w + gap
        x = panel.centerx - total // 2
        y = panel.bottom - max(btn_h + 14, int(panel.h * 0.25))
        self.again_button = pygame.Rect(x, y, btn_w, btn_h)
        self.menu_button_big = pygame.Rect(x + btn_w + gap, y, btn_w, btn_h)

    def winner_text_pos(self, fraction):
        """Vertical position of a line of text inside the winner panel."""
        return self.winner_panel.top + int(self.winner_panel.h * fraction)


class MenuLayout(Layout):
    """Geometry of the menu screens (splash, main, difficulty, target, rules)."""

    def __init__(self, size):
        super().__init__(size)
        self.margin = clamp(int(round(min(self.w, self.h) * 0.06)), 14, 70)
        self.frieze_h = clamp(int(round(52 * self.sy)), 26, 70)
        self.button_w = clamp(int(self.w * (0.82 if self.portrait else 0.30)), 240, 420)
        self.button_h = clamp(int(round(62 * self.ui)), 48, 84)
        self.gap = clamp(int(round(18 * self.ui)), 10, 26)
        self.title_size = clamp(int(round(96 * self.ui)), 34, 110)
        self.heading_size = clamp(int(round(52 * self.ui)), 22, 58)

    # ------------------------------------------------------------- titles
    def title_positions(self):
        """(eye_center_y, title_y, subtitle_y) of the splash/main screens."""
        if self.portrait:
            return int(self.h * 0.09), int(self.h * 0.145), int(self.h * 0.195)
        return int(self.h * 0.164), int(self.h * 0.292), int(self.h * 0.364)

    def eye_width(self):
        return clamp(int(round(150 * self.ui)), 70, 220)

    @property
    def heading_y(self):
        return int(self.h * (0.12 if self.portrait else 0.21))

    # ------------------------------------------------------------ buttons
    def splash_buttons(self):
        height = clamp(int(round(76 * self.ui)), 54, 92)
        return [self.centered(int(self.h * 0.65), self.button_w, height)]

    def main_buttons(self):
        total = 4 * self.button_h + 3 * self.gap
        y0 = int(self.h * (0.34 if self.portrait else 0.40))
        y0 = min(y0, self.h - self.margin - self.frieze_h - total)
        return [self.centered(y0 + i * (self.button_h + self.gap),
                              self.button_w, self.button_h)
                for i in range(4)]

    def difficulty_buttons(self):
        width = clamp(int(self.w * (0.82 if self.portrait else 0.33)), 240, 420)
        y0 = int(self.h * (0.30 if self.portrait else 0.33))
        return [self.centered(y0 + i * (self.button_h + self.gap), width, self.button_h)
                for i in range(2)]

    def back_button(self):
        width = clamp(int(self.w * 0.18), 170, 240)
        height = max(48, int(round(54 * self.ui)))
        return self.centered(self.h - self.margin - height, width, height)

    def target_grid(self):
        """Rects of the five target-score buttons (same order as TARGET_SCORES)."""
        count = 5
        if self.w >= 1000:
            cols = 5
        elif self.w >= 520:
            cols = 3
        else:
            cols = 2
        rows = (count + cols - 1) // cols
        gap = clamp(int(self.gap * 1.1), 10, 30)
        desc = self.font(18)          # room for the description under every row
        width = min(190, (self.w - 2 * self.margin - (cols - 1) * gap) // cols)
        height = clamp(int(round(84 * self.ui)), 54, 100)
        row_step = height + gap + desc
        total_h = rows * height + (rows - 1) * (gap + desc)
        y0 = int(self.h * (0.30 if self.portrait else 0.40))
        y0 = min(y0, self.h - self.margin - self.frieze_h - total_h - 60)
        rects = []
        for i in range(count):
            row, col = divmod(i, cols)
            in_row = min(cols, count - row * cols)
            row_w = in_row * width + (in_row - 1) * gap
            x0 = (self.w - row_w) // 2
            rects.append(pygame.Rect(x0 + col * (width + gap),
                                     y0 + row * row_step, width, height))
        return rects

    def target_help_pos(self):
        return (self.w // 2, self.heading_y + self.heading_size + self.font(14))

    def target_desc_positions(self):
        return [(r.centerx, r.bottom + self.font(10)) for r in self.target_grid()]

    def rules_panel(self):
        if self.portrait:
            return pygame.Rect(self.margin, int(self.h * 0.16),
                               self.w - 2 * self.margin, int(self.h * 0.64))
        return pygame.Rect(
            int(self.w * 0.156), int(self.h * 0.26),
            int(self.w * 0.688), int(self.h * 0.53),
        )
