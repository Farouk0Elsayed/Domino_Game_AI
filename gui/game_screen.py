"""The active game screen: table, board layout, hands, boneyard, animations and input."""
import math
import threading

import pygame

from game.domino import Domino_Tile
from gui import theme
from gui.components import Button, draw_panel, draw_tile, draw_tile_back
from gui.layout import GameLayout
from gui.theme import (
    CARNELIAN,
    GOLD,
    GOLD_DARK,
    GOLD_LIGHT,
    IVORY,
    LAPIS_DARK,
    SAND,
    TURQUOISE,
    draw_ankh,
    draw_frieze,
    draw_lotus,
    draw_text,
    draw_text_fit,
    vertical_gradient,
)
from gui.touch import is_android, normalize_touch_event

# --- reference layout (1280x720) -------------------------------------------
# Kept as module constants for backwards compatibility; the live geometry is
# computed by GameLayout from the real screen size (see gui/layout.py).
_REFERENCE = GameLayout((1280, 720))
TABLE = _REFERENCE.table
PLAY_AREA = _REFERENCE.play_area
BONEYARD = _REFERENCE.boneyard

# Board tile sizing. The layout chooses the largest size that fits.
TILE_MAX_L = 110       # biggest long side (only a few tiles on the table)
TILE_MIN_L = 44         # smallest long side (table completely crowded)
TURN_TILES = 2          # vertical tiles laid at every corner of the snake
V_A_ON_TOP = True       # draw_tile(horizontal=False) draws the first value on top
HAND_SHORT = 52                                 # short side of a hand tile (reference)
ANIM_MS = 280                                   # tile slide animation


def display_name(player):
    """Translate the internal player names for display."""
    return {
        "AI": theme.tr("ai_name"),
        "Player 1": theme.tr("p1"),
        "Player 2": theme.tr("p2"),
    }.get(player.name, player.name)


class Game_Screen:
    def __init__(self, screen, game_manager):
        self.screen = screen
        self.gm = game_manager
        self.exit_to_menu = False
        self.layout = None
        self.resize(screen)
        self._reset_round_state()
        self.gm.start()
        self._announce_opening()
        self.handover = self.gm.game_mode == "pvp"

    # ------------------------------------------------------------- layout
    def resize(self, surface):
        """Recompute the layout for a new screen size (window resize / rotation).
        The match state is untouched: resizing never restarts the game."""
        self.screen = surface
        self.layout = GameLayout(surface.get_size())
        self.w, self.h = self.layout.size
        self.play_area = self.layout.play_area
        self._layout_cache = None
        self.static_bg = self._build_background()
        self.menu_btn_small = Button(*self.layout.menu_button, "menu", small=True)
        self.again_btn = Button(*self.layout.again_button, "again")
        self.menu_btn = Button(*self.layout.menu_button_big, "menu")
        self.ready_btn = Button(*self.layout.ready_button, "ready")

    # ------------------------------------------------------------- state
    def _reset_round_state(self):
        self.selected_tile = None
        self.hand_rects = []
        self.slot_rects = {}
        self.anim = None
        self.message = ("", 0)
        self.next_action_time = 0
        self.pass_timer = None
        self.ai_thread = None
        self.ai_action = None
        self.ai_min_until = 0
        self.handover = False

    def new_round(self):
        self._reset_round_state()
        self.gm.new_round()
        self._announce_opening()
        self.handover = self.gm.game_mode == "pvp"

    def new_match(self):
        """Reset the match score and deal a fresh round (after the match ended)."""
        self._reset_round_state()
        self.gm.new_match()
        self._announce_opening()
        self.handover = self.gm.game_mode == "pvp"

    def _announce_opening(self):
        starter = self.gm.last_action[3]
        self.set_message(theme.tr("opens", display_name(starter)), 2500)
        self.next_action_time = pygame.time.get_ticks() + 900

    def set_message(self, text, duration=2200):
        self.message = (text, pygame.time.get_ticks() + duration)

    def _animating(self):
        return self.anim is not None and pygame.time.get_ticks() - self.anim["t0"] < ANIM_MS

    def view_player(self):
        """Whose hand is shown face-up at the bottom."""
        return self.gm.players[0] if self.gm.game_mode == "pve" else self.gm.get_current_player()

    def other_player(self, player):
        return [p for p in self.gm.players if p is not player][0]

    # ------------------------------------------------------------ update
    def update(self, game_state=None):
        """Advance the game: AI turns (in a worker thread), automatic passes, etc."""
        gm = self.gm
        now = pygame.time.get_ticks()
        if not gm.is_game_over():
            gm.check_round_end()
        if gm.is_game_over() or self.handover or self._animating() or now < self.next_action_time:
            return
        player = gm.get_current_player()
        if player.is_ai():
            self._update_ai(now)
        else:
            self._update_human(now)

    def _update_ai(self, now):
        if self.ai_thread is None:
            self.ai_min_until = now + 700
            self.ai_action = None
            self.ai_thread = threading.Thread(target=self._ai_worker, daemon=True)
            self.ai_thread.start()
        elif not self.ai_thread.is_alive() and now >= self.ai_min_until:
            action, self.ai_action, self.ai_thread = self.ai_action, None, None
            self._apply(action, from_pos=(self.w // 2, self.layout.frieze_h + 10))

    def _ai_worker(self):
        """Runs in a thread: the search never freezes the window."""
        try:
            self.ai_action = self.gm.ai_think()
        except Exception as exc:
            print("AI error, using fallback move:", exc)
            player = self.gm.get_current_player()
            moves = self.gm.engine.get_legal_moves(player)
            if moves:
                self.ai_action = ("play", moves[0][0], moves[0][1])
            elif self.gm.engine.can_draw(player):
                self.ai_action = ("draw",)
            else:
                self.ai_action = ("pass",)

    def _update_human(self, now):
        gm = self.gm
        player = gm.get_current_player()
        if gm.engine.get_legal_moves(player):
            self.pass_timer = None
            return
        if gm.engine.can_draw(player):
            self.pass_timer = None
            return
        if self.pass_timer is None:
            self.pass_timer = now + 1400
            self.set_message(theme.tr("auto_pass"), 1400)
        elif now >= self.pass_timer:
            self.pass_timer = None
            self._apply(("pass",))

    def _apply(self, action, from_pos=None):
        """Apply an action to the game and start the matching animation / message."""
        gm = self.gm
        player = gm.get_current_player()
        now = pygame.time.get_ticks()
        if action[0] == "play":
            self.anim = {
                "side": str(action[2]).lower(),
                "from": from_pos or (self.w // 2, self.layout.frieze_h + 10),
                "t0": now,
            }
            gm.apply_action(action)
        elif action[0] == "draw":
            gm.apply_action(action)
            self.next_action_time = now + 550
            if player.is_ai():
                self.set_message(theme.tr("drew", display_name(player)), 1200)
        else:
            gm.apply_action(action)
            self.next_action_time = now + 700
            self.set_message(theme.tr("passed", display_name(player)), 1600)
        self.selected_tile = None
        if gm.game_mode == "pvp" and not gm.is_game_over() and gm.get_current_player() is not player:
            self.handover = True

    # ------------------------------------------------------------ events
    def handle_events(self, event):
        gm = self.gm
        # Android delivers taps as FINGER events: reuse the mouse handlers.
        event = normalize_touch_event(event, self.screen.get_size())
        if self.menu_btn_small.handle_event(event):
            self.exit_to_menu = True
            return
        if event.type == pygame.KEYDOWN:
            if event.key == pygame.K_ESCAPE or (
                hasattr(pygame, "K_AC_BACK") and event.key == pygame.K_AC_BACK
            ):
                self.exit_to_menu = True
            elif event.key == pygame.K_SPACE:
                self._try_human_draw()
            return
        if gm.is_game_over():
            if not self._animating():
                if self.again_btn.handle_event(event):
                    if gm.is_match_over():
                        self.new_match()
                    else:
                        self.new_round()
                elif self.menu_btn.handle_event(event):
                    self.exit_to_menu = True
            return
        if self.handover:
            if self.ready_btn.handle_event(event):
                self.handover = False
            return
        if event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:  # noqa: SIM102
            if gm.is_human_turn() and not self._animating():
                self._handle_click(event.pos)

    def _handle_click(self, pos):
        if self.selected_tile is not None and self.handle_move_selection(pos):
            return
        if self.handle_tile_selection(pos):
            return
        if self.layout.boneyard.collidepoint(pos):
            self._try_human_draw()
            return
        self.selected_tile = None

    def _try_human_draw(self):
        gm = self.gm
        if gm.is_human_turn() and not gm.is_game_over() and not self.handover and not self._animating():
            player = gm.get_current_player()
            if not gm.engine.get_legal_moves(player) and gm.engine.can_draw(player):
                self._apply(("draw",))

    def handle_tile_selection(self, position):
        """Click on a hand tile: play it directly if only one side fits, otherwise select it."""
        for tile, rect in reversed(self.hand_rects):
            if rect.collidepoint(position):
                sides = self.gm.engine.get_valid_sides(tile)
                if not sides:
                    self.set_message(theme.tr("no_match"), 1200)
                elif len(sides) == 1:
                    self._apply(("play", tile, sides[0]), from_pos=rect.topleft)
                elif self.selected_tile == tile:
                    self.selected_tile = None
                else:
                    self.selected_tile = tile
                return True
        return False

    def handle_move_selection(self, position):
        """With a tile selected, click one of the glowing board slots to choose the side."""
        sides = self.gm.engine.get_valid_sides(self.selected_tile)
        for side in ("left", "right"):
            rect = self.slot_rects.get(side)
            if side in sides and rect and rect.inflate(16, 16).collidepoint(position):
                tile = self.selected_tile
                src = next(
                    (r for t, r in self.hand_rects if t == tile),
                    pygame.Rect(self.w // 2, self.layout.hand_y, 1, 1),
                )
                self._apply(("play", tile, side), from_pos=src.topleft)
                return True
        return False

    # -------------------------------------------------------------- draw
    def _build_background(self):
        lay = self.layout
        w, h = lay.w, lay.h
        bg = vertical_gradient((w, h), (58, 44, 30), (24, 18, 14))
        shelf = pygame.Rect(0, lay.shelf_y, w, h - lay.shelf_y)
        bg.blit(vertical_gradient(shelf.size, SAND, (150, 120, 75)), shelf.topleft)
        pygame.draw.line(bg, GOLD, (0, lay.shelf_y), (w, lay.shelf_y), max(2, w // 320))
        draw_frieze(bg, pygame.Rect(0, 0, w, lay.frieze_h))

        table = lay.table
        radius = max(8, min(22, table.h // 14))
        felt = vertical_gradient(table.size, (24, 98, 122), (10, 50, 78))
        lattice = pygame.Surface(table.size, pygame.SRCALPHA)
        cell = max(22, table.w // 24)
        for k in range(-table.height, table.width, cell):
            pygame.draw.line(
                lattice, (255, 255, 255, 14),
                (k, 0), (k + table.height, table.height), 1
            )
            pygame.draw.line(
                lattice, (255, 255, 255, 14),
                (k + table.height, 0), (k, table.height), 1
            )
        felt.blit(lattice, (0, 0))
        mask = pygame.Surface(table.size, pygame.SRCALPHA)
        pygame.draw.rect(mask, (255, 255, 255, 255), mask.get_rect(), border_radius=radius)
        felt = felt.convert_alpha()
        felt.blit(mask, (0, 0), special_flags=pygame.BLEND_RGBA_MIN)
        bg.blit(felt, table.topleft)
        pygame.draw.rect(bg, GOLD, table, max(2, min(5, table.h // 80)), border_radius=radius)
        pygame.draw.rect(bg, GOLD_DARK, table.inflate(-16, -16), 2, border_radius=max(4, radius - 4))
        corner_r = max(10, min(22, table.h // 16))
        for corner in (table.topleft, table.topright, table.bottomleft, table.bottomright):
            pygame.draw.circle(bg, LAPIS_DARK, corner, corner_r)
            pygame.draw.circle(bg, GOLD, corner, corner_r, 3)
            draw_ankh(bg, corner[0], corner[1], corner_r, GOLD, 2)
        return bg

    def draw(self):
        self.screen.blit(self.static_bg, (0, 0))
        self.menu_btn_small.draw(self.screen)
        self.draw_opponent_info()
        self.draw_board()
        self.draw_boneyard()
        self.draw_player_hand()
        self.draw_turn_indicator()
        self.draw_game_status()
        if self.gm.is_game_over() and not self._animating():
            self.draw_winner()
        elif self.handover:
            self._draw_handover()

    # --- opponent ---------------------------------------------------------
    def draw_opponent_info(self):
        gm = self.gm
        lay = self.layout
        opp = self.other_player(self.view_player())
        n = opp.get_hand_size()
        label = f"{display_name(opp)}  •  " + theme.tr("opp_tiles", n)
        draw_text_fit(
            self.screen, label, lay.opp_text, lay.w // 2, lay.font(24), GOLD,
            bold=True, anchor="left"
        )
        if not lay.portrait:
            short = lay.opp_short
            step = short + max(3, short // 5)
            total = n * step - (step - short)
            x0 = lay.w // 2 - total // 2
            for i in range(n):
                draw_tile_back(self.screen, pygame.Rect(x0 + i * step, lay.opp_row_y, short, short * 2))
        if gm.game_mode == "pve":
            draw_text_fit(
                self.screen, theme.tr("level", theme.tr(gm.difficulty)),
                lay.opp_level, lay.w // 2, lay.font(18), SAND, anchor="left"
            )

    # --- board ------------------------------------------------------------
    @staticmethod
    def _next_row_has_double(tiles, i, d, edge, x_min, x_max, L, S):
        """Check whether the next row contains a double before it wraps."""
        e = edge
        for tile in tiles[i:]:
            w = S if tile.is_double() else L
            new_e = e + d * w
            if d == 1:
                if new_e + S > x_max:
                    return False
            else:
                if new_e - S < x_min:
                    return False
            if tile.is_double():
                return True
            e = new_e
        return False

    def _layout_arm(
        self, tiles, start_rect, arm, L, S, x_min, x_max,
        first_row_double=False
    ):
        """Build one compact snake arm, returning tile rectangles in chain order."""
        d = 1 if arm == "right" else -1
        edge = start_rect.right if d == 1 else start_rect.left
        cy = start_rect.centery
        turn_left = 0
        v_x = 0
        v_top = 0
        row_has_double = first_row_double
        out = []

        for i, tile in enumerate(tiles):
            if turn_left == 0:
                horizontal = not tile.is_double()
                w, h = (L, S) if horizontal else (S, L)
                new_edge = edge + d * w

                if d == 1:
                    fits = new_edge + S <= x_max
                else:
                    fits = new_edge - S >= x_min

                if fits:
                    r = pygame.Rect(edge if d == 1 else edge - w, 0, w, h)
                    r.centery = cy
                    edge = new_edge
                    if not horizontal:
                        row_has_double = True
                    out.append((r, (d == 1) != (arm == "right"), horizontal))
                    continue

                # A corner must have room for all vertical turn tiles and
                # enough clearance for the following row.
                corner_top = cy - S // 2
                required_height = TURN_TILES * L + S
                if corner_top + required_height > self.play_area.bottom:
                    # Keep a candidate outside the area; the layout search
                    # will retry with smaller tiles.
                    r = pygame.Rect(edge if d == 1 else edge - w, 0, w, h)
                    r.centery = cy
                    edge = new_edge
                    out.append((r, (d == 1) != (arm == "right"), horizontal))
                    continue

                v_x = edge if d == 1 else edge - S
                v_top = corner_top
                turn_left = TURN_TILES

            # Vertical tiles form the corner column.
            r = pygame.Rect(v_x, v_top, S, L)
            v_top = r.bottom
            turn_left -= 1
            out.append((r, (arm == "right") != V_A_ON_TOP, False))

            if turn_left == 0:
                cy = r.bottom - S // 2
                if row_has_double:
                    cy += S // 2
                d = -d
                edge = r.right if d == 1 else r.left

                if self._next_row_has_double(
                    tiles, i + 1, d, edge, x_min, x_max, L, S
                ):
                    cy += S // 2

                row_has_double = False

        return out

    def _try_layout(self, tiles, fake, L, half=False, force=False):
        """Try to place the chain without overlap using the requested strategy."""
        S = L // 2
        gap = max(6, S // 6)
        mid = self.play_area.centerx

        bounds = {
            "right": (mid + gap if half else self.play_area.left, self.play_area.right),
            "left": (self.play_area.left, mid - gap if half else self.play_area.right),
        }

        board = self.gm.engine.board
        start_index = board.start_index
        first = tiles[start_index]
        first_horizontal = not first.is_double()
        w, h = (L, S) if first_horizontal else (S, L)

        start = pygame.Rect(0, 0, w, h)
        start.centerx = mid
        start.centery = self.play_area.top + S + 6

        right = self._layout_arm(
            list(tiles[start_index + 1:]) + [fake],
            start, "right", L, S, *bounds["right"],
            first_row_double=first.is_double()
        )
        left = self._layout_arm(
            list(reversed(tiles[:start_index])) + [fake],
            start, "left", L, S, *bounds["left"],
            first_row_double=first.is_double()
        )

        if not force:
            all_rects = [start] + [r for r, _, _ in right + left]

            if any(not self.play_area.contains(r) for r in all_rects):
                return None

            for i, ra in enumerate(all_rects):
                for rb in all_rects[i + 1:]:
                    if ra.colliderect(rb):
                        return None

        placed = (
            list(reversed(left[:-1]))
            + [(start, False, first_horizontal)]
            + right[:-1]
        )
        slots = {
            "right": right[-1][0],
            "left": left[-1][0],
        }
        return placed, slots

    def _layout_board(self):
        """Prefer a compact two-half snake and shrink tiles only when needed.

        The result is cached: the chain only changes when a tile is played,
        so the expensive size search runs once per move instead of per frame.
        """
        tiles = self.gm.engine.board.get_tiles()
        if not tiles:
            return [], {}

        key = (tuple(t.get_value() for t in tiles), self.play_area.size)
        if self._layout_cache is not None and self._layout_cache[0] == key:
            return self._layout_cache[1]

        lay = self.layout
        fake = Domino_Tile(0, 1)
        result = None

        # Compact layout is the first choice at every chain length.
        # Full-width layout remains a fallback if the compact layout cannot fit.
        for L in range(lay.tile_max, lay.tile_min - 1, -lay.tile_step):
            result = self._try_layout(tiles, fake, L, half=True)

            if result is None:
                result = self._try_layout(tiles, fake, L, half=False)

            if result is not None:
                break

        if result is None:
            result = self._try_layout(
                tiles, fake, lay.tile_min, half=True, force=True
            )

        placed, slots = result

        # Center the complete chain vertically inside the play area.
        rects = [r for r, _, _ in placed] + list(slots.values())
        top = min(r.top for r in rects)
        bottom = max(r.bottom for r in rects)
        shift = (self.play_area.top + self.play_area.bottom - top - bottom) // 2

        placed = [
            (r.move(0, shift), swapped, horizontal)
            for r, swapped, horizontal in placed
        ]
        slots = {
            side: rect.move(0, shift)
            for side, rect in slots.items()
        }

        self._layout_cache = (key, (placed, slots))
        return placed, slots

    def draw_board(self):
        board = self.gm.engine.board
        tiles = board.get_tiles()
        placed, slots = self._layout_board()
        self.slot_rects = slots
        now = pygame.time.get_ticks()

        anim_index = None
        if self._animating():
            anim_index = len(tiles) - 1 if self.anim["side"] == "right" else 0

        for i, (tile, (rect, swapped, horizontal)) in enumerate(zip(tiles, placed)):
            rect = rect.copy()

            if i == anim_index:
                t = (now - self.anim["t0"]) / ANIM_MS
                t = 1 - (1 - t) ** 3
                fx, fy = self.anim["from"]
                rect.topleft = (
                    int(fx + (rect.left - fx) * t),
                    int(fy + (rect.top - fy) * t),
                )

            a, b = tile.get_value()
            if swapped:
                a, b = b, a

            draw_tile(self.screen, rect, a, b, horizontal=horizontal)

        if self.selected_tile is not None and self.handover is False:
            pulse = 0.5 + 0.5 * math.sin(now / 160)
            for side in self.gm.engine.get_valid_sides(self.selected_tile):
                if side in slots:
                    r = slots[side]
                    glow = pygame.Surface(r.size, pygame.SRCALPHA)
                    pygame.draw.rect(
                        glow,
                        (*GOLD_LIGHT, int(60 + 80 * pulse)),
                        glow.get_rect(),
                        border_radius=8,
                    )
                    self.screen.blit(glow, r.topleft)
                    pygame.draw.rect(self.screen, GOLD_LIGHT, r, 3, border_radius=8)

    # --- boneyard ----------------------------------------------------------
    def draw_boneyard(self):
        gm = self.gm
        lay = self.layout
        rect = lay.boneyard
        draw_panel(self.screen, rect, (8, 22, 60), 200)
        count = gm.engine.deck.remaining_count()
        margin = max(8, lay.font(12))

        if lay.portrait:
            # Horizontal strip: tile stack on the left, count and hint next
            # to it, so the whole control fits a phone-width bar.
            short = max(12, (rect.height - 2 * margin) // 2)
            for k in range(min(count, 4)):
                draw_tile_back(
                    self.screen,
                    pygame.Rect(rect.left + margin + k * max(2, short // 6),
                                rect.centery - short, short, short * 2)
                )
            if count == 0:
                draw_text(self.screen, "—", (rect.left + margin + short, rect.centery),
                          lay.font(40), (160, 160, 160))
            draw_text(self.screen, theme.tr("boneyard", count),
                      (rect.centerx + short // 2, rect.centery),
                      lay.font(20), IVORY)
        else:
            cx = rect.centerx
            tile_w = int(rect.w * 0.49)
            tile_h = int(tile_w * 1.53)
            cy = rect.top + int(rect.h * 0.335)
            for k in range(min(count, 4)):
                draw_tile_back(
                    self.screen,
                    pygame.Rect(cx - tile_w // 2 + k * 5, cy - tile_h // 2 - k * 5,
                                tile_w, tile_h)
                )
            if count == 0:
                draw_text(self.screen, "—", (cx, cy), lay.font(40), (160, 160, 160))
            draw_text(
                self.screen, theme.tr("boneyard", count),
                (cx, rect.top + int(rect.h * 0.67)), lay.font(20), IVORY
            )

        player = gm.get_current_player()
        if (
            gm.is_human_turn()
            and not gm.is_game_over()
            and not self.handover
            and not gm.engine.get_legal_moves(player)
            and gm.engine.can_draw(player)
        ):
            pulse = 0.5 + 0.5 * math.sin(pygame.time.get_ticks() / 150)
            pygame.draw.rect(
                self.screen, GOLD_LIGHT, rect.inflate(6, 6),
                int(3 + 3 * pulse), border_radius=16
            )
            pos = (
                (rect.right - margin, rect.centery) if lay.portrait
                else (rect.centerx, rect.top + int(rect.h * 0.825))
            )
            draw_text_fit(
                self.screen, theme.tr("draw"), pos,
                rect.width // 3 if lay.portrait else rect.w,
                lay.font(32), GOLD_LIGHT, bold=True,
                anchor="right" if lay.portrait else "center",
            )

    # --- player hand -------------------------------------------------------
    def draw_player_hand(self):
        gm = self.gm
        lay = self.layout
        viewer = self.view_player()
        tiles = viewer.get_hand()
        n = len(tiles)
        self.hand_rects = []

        label = (
            theme.tr("hand_of", display_name(viewer))
            if gm.game_mode == "pvp"
            else theme.tr("you")
        )
        draw_text(
            self.screen, label, lay.hand_label,
            lay.font(22), LAPIS_DARK, bold=True, anchor="left", shadow=False
        )

        if n == 0 or self.handover:
            return

        gap = lay.hand_gap
        step = lay.hand_short + gap
        if n * step - gap > lay.hand_max_width:
            step = (lay.hand_max_width - lay.hand_short) / max(1, n - 1)

        total = int(step * (n - 1) + lay.hand_short)
        x0 = (lay.w - total) // 2
        my_turn = gm.get_current_player() is viewer and not gm.is_game_over()
        # Touch devices have no hover state (the last tap would stick).
        mouse = (0, 0) if is_android() else pygame.mouse.get_pos()
        selected_lift = max(8, lay.hand_short // 2)
        hover_lift = max(4, lay.hand_short // 4)

        for i, tile in enumerate(tiles):
            rect = pygame.Rect(
                int(x0 + i * step), lay.hand_y,
                lay.hand_short, lay.hand_short * 2
            )
            playable = my_turn and bool(gm.engine.get_valid_sides(tile))
            hovered = rect.collidepoint(mouse) and my_turn

            if tile == self.selected_tile:
                rect.y -= selected_lift
            elif hovered:
                rect.y -= hover_lift

            glow = (
                GOLD_LIGHT
                if playable and my_turn and (tile == self.selected_tile or hovered)
                else GOLD if playable and my_turn else None
            )

            draw_tile(
                self.screen, rect, tile.left, tile.right,
                horizontal=False, dim=my_turn and not playable, glow=glow
            )
            self.hand_rects.append((tile, rect))

    # --- status ------------------------------------------------------------
    def draw_turn_indicator(self):
        gm = self.gm
        lay = self.layout
        if gm.is_game_over():
            return

        text, until = self.message
        now = pygame.time.get_ticks()
        player = gm.get_current_player()
        color = GOLD_LIGHT

        if now < until:
            label = text
        elif player.is_ai():
            label = theme.tr("ai_thinking").rstrip(".") + "." * (1 + (now // 400) % 3)
        elif gm.engine.can_draw(player) and not gm.engine.get_legal_moves(player):
            label = theme.tr("draw_hint")
            color = (255, 200, 120)
        elif gm.game_mode == "pve":
            label = theme.tr("your_turn")
        else:
            label = theme.tr("turn_of", display_name(player))

        draw_text_fit(
            self.screen, label, lay.turn_pos, lay.w - lay.font(40),
            lay.font(28), color, bold=True
        )

    def draw_game_status(self):
        gm = self.gm
        lay = self.layout
        a, b = gm.players

        if lay.portrait:
            line = (f"{display_name(a)} {gm.scores[a.name]}  •  "
                    f"{display_name(b)} {gm.scores[b.name]}")
            draw_text_fit(self.screen, line, lay.scores_pos, lay.w // 2,
                          lay.font(20), IVORY, anchor="right")
            draw_text_fit(self.screen, theme.tr("first_to", gm.target_score),
                          lay.target_pos, lay.w // 2, lay.font(15), SAND,
                          anchor="right")
            return

        line1 = f"{theme.tr('score')}:  {display_name(a)} {gm.scores[a.name]}"
        line2 = f"{display_name(b)} {gm.scores[b.name]}"

        draw_text(
            self.screen, line1, lay.scores_pos,
            lay.font(20), IVORY, anchor="right"
        )
        draw_text(
            self.screen, line2, lay.score2_pos,
            lay.font(20), IVORY, anchor="right"
        )
        draw_text(
            self.screen, theme.tr("first_to", gm.target_score),
            lay.target_pos, lay.font(16), SAND, anchor="right"
        )

    def draw_winner(self):
        gm = self.gm
        lay = self.layout
        result = gm.round_result
        veil = pygame.Surface(lay.size, pygame.SRCALPHA)
        veil.fill((0, 0, 0, 150))
        self.screen.blit(veil, (0, 0))

        panel = lay.winner_panel
        draw_panel(self.screen, panel, (10, 22, 64), 240, GOLD, 22)
        draw_frieze(
            self.screen,
            pygame.Rect(panel.left + 20, panel.top + 14, panel.width - 40,
                        max(14, lay.font(36)))
        )

        match_over = gm.is_match_over()
        winner = result["winner"]

        if match_over:
            champion = gm.get_match_winner()
            title = (
                theme.tr("draw_game")
                if champion is None
                else theme.tr("match_wins", display_name(champion))
            )
        else:
            title = (
                theme.tr("draw_game")
                if winner is None
                else theme.tr("wins", display_name(winner))
            )

        draw_text_fit(
            self.screen, title, (panel.centerx, lay.winner_text_pos(0.22)),
            panel.width - lay.font(30), lay.font(64), GOLD, bold=True, title=True,
            minimum=lay.font(20),
        )

        reason = {
            "domino": "domino",
            "blocked": "blocked",
            "draw": "blocked_draw",
        }[result["reason"]]

        draw_text_fit(
            self.screen, theme.tr(reason),
            (panel.centerx, lay.winner_text_pos(0.415)),
            panel.width - lay.font(40), lay.font(26), IVORY,
            minimum=lay.font(14),
        )

        if winner is not None:
            draw_text_fit(
                self.screen, theme.tr("points", result["points"]),
                (panel.centerx, lay.winner_text_pos(0.535)),
                panel.width - lay.font(40), lay.font(34), GOLD_LIGHT, bold=True,
                minimum=lay.font(16),
            )

        a, b = gm.players
        if match_over:
            line = theme.tr("final_score", gm.scores[a.name], gm.scores[b.name])
            size = lay.font(26)
        else:
            line = theme.tr(
                "match_score",
                f"{display_name(a)} {gm.scores[a.name]} - "
                f"{gm.scores[b.name]} {display_name(b)}"
            )
            size = lay.font(22)
        draw_text_fit(
            self.screen, line, (panel.centerx, lay.winner_text_pos(0.64)),
            panel.width - lay.font(40), size, IVORY, minimum=lay.font(13),
        )

        self.again_btn.text = "new_match" if match_over else "again"
        self.again_btn.draw(self.screen)
        self.menu_btn.draw(self.screen)

    def _draw_handover(self):
        lay = self.layout
        veil = pygame.Surface(lay.size, pygame.SRCALPHA)
        veil.fill((8, 16, 40, 250))
        self.screen.blit(veil, (0, 0))
        for band in lay.handover_friezes:
            draw_frieze(self.screen, band)
        draw_text_fit(
            self.screen,
            theme.tr("pass_device", display_name(self.gm.get_current_player())),
            lay.handover_text, lay.w - 2 * lay.margin, lay.font(54),
            GOLD, bold=True, title=True, minimum=lay.font(20),
        )
        self.ready_btn.draw(self.screen)
