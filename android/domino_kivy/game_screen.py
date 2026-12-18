"""The Kivy game screen: table, board, hands, boneyard and dialogs.

All rules live in the existing ``game`` package - this screen only calls
``Game_Manager`` and renders its state, so the Android UI never duplicates
the engine. The heavy AI search runs in a worker thread and its result is
applied on the Kivy main thread.
"""
import threading

from kivy.clock import Clock
from kivy.metrics import dp, sp
from kivy.uix.boxlayout import BoxLayout
from kivy.uix.floatlayout import FloatLayout
from kivy.uix.label import Label
from kivy.uix.modalview import ModalView
from kivy.uix.screenmanager import Screen
from kivy.uix.scrollview import ScrollView
from kivy.uix.widget import Widget

from game.game_manager import Game_Manager

from . import view_model
from .palette import GOLD, GOLD_LIGHT, IVORY, LAPIS_DARK, SAND, rgba
from .widgets import AELabel, EgyptButton, FeltArea, TileWidget

BOARD_LONG = dp(48)
BOARD_SHORT = dp(24)
HAND_SHORT = dp(34)
OPP_BACK = dp(13)


def _center_row(widget, height):
    """Horizontally centre a fixed-size widget inside a vertical layout."""
    row = BoxLayout(size_hint_y=None, height=height)
    row.add_widget(Widget())
    row.add_widget(widget)
    row.add_widget(Widget())
    return row


class GameScreen(Screen):
    def __init__(self, app, **kwargs):
        super().__init__(**kwargs)
        self.app = app
        self.gm = None
        self.selected = None
        self.handover = False
        self.thinking = False
        self._modal = None
        self._result_shown = False
        self._ai_ticks = 0
        self._generation = 0
        self._build()

    # ------------------------------------------------------------ widgets
    def _build(self):
        root = BoxLayout(orientation="vertical", padding=dp(6), spacing=dp(4))
        self.add_widget(root)

        top = BoxLayout(size_hint_y=None, height=dp(34), spacing=dp(6))
        self.opp_label = AELabel(halign="left", font_size=sp(14), bold=True,
                                 color=rgba(GOLD))
        self.score_label = AELabel(halign="right", font_size=sp(13),
                                   color=rgba(IVORY))
        menu_btn = EgyptButton(text="Menu", font_scale=0.85,
                               size_hint=(None, 1), width=dp(64))
        menu_btn.bind(on_release=lambda *_: self.app.go_menu())
        top.add_widget(self.opp_label)
        top.add_widget(self.score_label)
        top.add_widget(menu_btn)
        root.add_widget(top)

        self.turn_label = AELabel(font_size=sp(15), bold=True,
                                  color=rgba(GOLD_LIGHT),
                                  size_hint_y=None, height=dp(24))
        root.add_widget(self.turn_label)

        self.side_row = BoxLayout(size_hint_y=None, height=0, spacing=dp(6))
        self.left_btn = EgyptButton(text="< Left", font_scale=0.85)
        self.right_btn = EgyptButton(text="Right >", font_scale=0.85)
        self.left_btn.bind(on_release=lambda *_: self._play_selected("left"))
        self.right_btn.bind(on_release=lambda *_: self._play_selected("right"))
        self.side_row.add_widget(self.left_btn)
        self.side_row.add_widget(self.right_btn)
        root.add_widget(self.side_row)

        table = FeltArea(orientation="vertical", padding=dp(6))
        self.board_scroll = ScrollView(do_scroll_y=False, bar_width=dp(3))
        self.board_row = BoxLayout(orientation="horizontal", size_hint=(None, 1),
                                   spacing=dp(1))
        self.board_row.bind(minimum_width=lambda *_: self._sync_board_width())
        self.board_scroll.bind(width=lambda *_: self._sync_board_width())
        self.board_scroll.add_widget(self.board_row)
        table.add_widget(self.board_scroll)
        root.add_widget(table)

        ends = BoxLayout(size_hint_y=None, height=dp(20))
        self.left_end_label = AELabel(font_size=sp(12), color=rgba(SAND))
        self.right_end_label = AELabel(font_size=sp(12), color=rgba(SAND),
                                       halign="right")
        ends.add_widget(self.left_end_label)
        ends.add_widget(self.right_end_label)
        root.add_widget(ends)

        bottom = BoxLayout(size_hint_y=None, height=dp(38), spacing=dp(6))
        self.boneyard_label = AELabel(font_size=sp(13), color=rgba(IVORY),
                                      halign="left")
        self.draw_btn = EgyptButton(text="Draw", font_scale=0.8,
                                    size_hint=(None, 1), width=dp(72))
        self.pass_btn = EgyptButton(text="Pass", font_scale=0.8,
                                    size_hint=(None, 1), width=dp(72))
        self.draw_btn.bind(on_release=lambda *_: self._draw())
        self.pass_btn.bind(on_release=lambda *_: self._pass())
        bottom.add_widget(self.boneyard_label)
        bottom.add_widget(self.draw_btn)
        bottom.add_widget(self.pass_btn)
        root.add_widget(bottom)

        self.hand_label = AELabel(font_size=sp(13), bold=True,
                                  color=rgba(SAND), halign="left",
                                  size_hint_y=None, height=dp(18))
        root.add_widget(self.hand_label)

        self.hand_scroll = ScrollView(do_scroll_y=False, size_hint_y=None,
                                      height=dp(76), bar_width=dp(3))
        self.hand_row = BoxLayout(orientation="horizontal", size_hint=(None, 1),
                                  spacing=dp(5))
        self.hand_row.bind(minimum_width=lambda *_: self._sync_hand_width())
        self.hand_scroll.bind(width=lambda *_: self._sync_hand_width())
        self.hand_scroll.add_widget(self.hand_row)
        root.add_widget(self.hand_scroll)

    # ------------------------------------------------------------- sizing
    def _sync_board_width(self):
        self.board_row.width = max(self.board_scroll.width,
                                   self.board_row.minimum_width)

    def _sync_hand_width(self):
        self.hand_row.width = max(self.hand_scroll.width,
                                  self.hand_row.minimum_width)

    # -------------------------------------------------------------- state
    def start_new(self, mode, difficulty, target_score):
        """Start a fresh match for the selected mode."""
        self._generation += 1
        self._ai_ticks = 0
        self._result_shown = False
        self.selected = None
        self.thinking = False
        self.handover = False
        self._close_modal()
        self.gm = Game_Manager(game_mode=mode, difficulty=difficulty or "medium",
                               target_score=target_score)
        self.gm.start()
        if mode == "pvp":
            self.handover = True
            self._refresh()
            self._show_handover()
        else:
            self._refresh()
            if self.gm.get_current_player().is_ai():
                self._run_ai()

    def _human_turn(self):
        gm = self.gm
        return (gm is not None and not self.thinking and not self.handover
                and not gm.is_game_over()
                and not gm.get_current_player().is_ai())

    # ------------------------------------------------------------- render
    def _refresh(self):
        gm = self.gm
        if gm is None:
            return
        if not gm.is_game_over():
            gm.check_round_end()
        opp = [p for p in gm.players if p is not view_model.viewer(gm)][0]
        self.opp_label.text = (f"{view_model.display_name(gm, opp)}  •  "
                               f"{opp.get_hand_size()} tiles")
        self.score_label.text = view_model.score_line(gm)
        self.turn_label.text = view_model.status_text(gm, thinking=self.thinking)
        self.boneyard_label.text = f"Boneyard: {view_model.boneyard_count(gm)}"
        self.draw_btn.disabled = self.thinking or not view_model.can_draw(gm)
        self.pass_btn.disabled = self.thinking or not view_model.must_pass(gm)
        left, right = view_model.ends(gm)
        self.left_end_label.text = f"Left end: {left}"
        self.right_end_label.text = f"Right end: {right}"
        self._rebuild_board()
        self._rebuild_hand()
        self._refresh_side_row()
        if gm.is_game_over() and not self._result_shown:
            self._show_result()

    def _rebuild_board(self):
        self.board_row.clear_widgets()
        row = view_model.board_row(self.gm)
        for first, second, horizontal in row:
            cell = FloatLayout(size_hint=(None, 1), width=BOARD_LONG)
            tile = TileWidget(values=(first, second), horizontal=horizontal,
                              size_hint=(None, None))
            if horizontal:
                tile.size = (BOARD_LONG, BOARD_SHORT)
            else:
                tile.size = (BOARD_SHORT, BOARD_LONG)
            tile.pos_hint = {"center_x": 0.5, "center_y": 0.5}
            cell.add_widget(tile)
            self.board_row.add_widget(cell)
        self._sync_board_width()
        Clock.schedule_once(lambda dt: setattr(self.board_scroll, "scroll_x", 1.0), 0.1)

    def _rebuild_hand(self):
        self.hand_row.clear_widgets()
        if self.handover:
            self.hand_label.text = "Hand hidden - pass the device"
            return
        gm = self.gm
        viewer = view_model.viewer(gm)
        self.hand_label.text = ("Your tiles" if gm.game_mode == "pve"
                                else f"{view_model.display_name(gm, viewer)}'s tiles")
        human = self._human_turn()
        for tile in view_model.hand(gm):
            widget = TileWidget(values=(tile.left, tile.right), horizontal=False,
                                size_hint=(None, 1), width=HAND_SHORT)
            widget.dim = human and not gm.engine.get_valid_sides(tile)
            widget.highlight = tile == self.selected
            widget.bind(on_release=lambda w, t=tile: self._on_tile(t))
            self.hand_row.add_widget(widget)
        self._sync_hand_width()

    def _refresh_side_row(self):
        sides = []
        if self.selected is not None and self._human_turn():
            sides = view_model.valid_sides(self.gm, self.selected)
        if sides:
            left, right = view_model.ends(self.gm)
            self.left_btn.text = f"< Left ({left})"
            self.right_btn.text = f"Right ({right}) >"
            self.left_btn.disabled = "left" not in sides
            self.right_btn.disabled = "right" not in sides
            self.side_row.height = dp(38)
            self.side_row.opacity = 1
        else:
            self.left_btn.disabled = True
            self.right_btn.disabled = True
            self.side_row.height = 0
            self.side_row.opacity = 0

    # ------------------------------------------------------------- input
    def _on_tile(self, tile):
        if not self._human_turn():
            return
        sides = self.gm.engine.get_valid_sides(tile)
        if not sides:
            self.turn_label.text = "This tile doesn't fit"
            return
        if len(sides) == 1:
            self._play(tile, sides[0])
        else:
            self.selected = None if self.selected == tile else tile
            self._refresh()

    def _play_selected(self, side):
        if self.selected is not None and self._human_turn():
            self._play(self.selected, side)

    def _play(self, tile, side):
        actor = self.gm.get_current_player()
        self.gm.apply_action(("play", tile, side))
        self.selected = None
        self._after_action(actor)

    def _draw(self):
        if not view_model.can_draw(self.gm) or self.thinking:
            return
        self.gm.apply_action(("draw",))
        self._refresh()

    def _pass(self):
        if not view_model.must_pass(self.gm) or self.thinking:
            return
        actor = self.gm.get_current_player()
        self.gm.apply_action(("pass",))
        self._after_action(actor)

    def _after_action(self, actor):
        self._ai_ticks = 0
        self._refresh()
        gm = self.gm
        if gm.is_game_over():
            return
        current = gm.get_current_player()
        if gm.game_mode == "pvp" and current is not actor:
            self.handover = True
            self._refresh()
            self._show_handover()
        elif current.is_ai():
            self._run_ai()

    # ----------------------------------------------------------------- AI
    def _run_ai(self):
        gm = self.gm
        if gm is None or self.thinking or gm.is_game_over():
            return
        if not gm.get_current_player().is_ai() or self._ai_ticks > 40:
            return
        self._ai_ticks += 1
        self.thinking = True
        self._refresh()
        threading.Thread(target=self._ai_worker, args=(self._generation,),
                         daemon=True).start()

    def _ai_worker(self, generation):
        gm = self.gm
        try:
            action = gm.ai_think()
        except Exception as exc:  # never leave the AI turn hanging
            print("AI error, using fallback move:", exc)
            player = gm.get_current_player()
            moves = gm.engine.get_legal_moves(player)
            if moves:
                action = ("play", moves[0][0], moves[0][1])
            elif gm.engine.can_draw(player):
                action = ("draw",)
            else:
                action = ("pass",)
        Clock.schedule_once(lambda dt: self._apply_ai(action, generation), 0)

    def _apply_ai(self, action, generation):
        if generation != self._generation:
            return  # the game was restarted meanwhile
        self.thinking = False
        gm = self.gm
        if gm is None or gm.is_game_over():
            self._refresh()
            return
        player = gm.get_current_player()
        try:
            if action[0] == "play":
                gm.apply_action(action)
            elif (action[0] == "draw" and gm.engine.can_draw(player)
                  and not gm.engine.get_legal_moves(player)):
                gm.apply_action(("draw",))
            elif (action[0] == "pass" and not gm.engine.can_draw(player)
                  and not gm.engine.get_legal_moves(player)):
                gm.apply_action(("pass",))
        except ValueError as exc:
            print("AI action rejected:", exc)
        self._refresh()
        if not gm.is_game_over() and gm.get_current_player().is_ai():
            Clock.schedule_once(lambda dt: self._run_ai(), 0.3)

    # -------------------------------------------------------------- modals
    def _close_modal(self):
        if self._modal is not None:
            self._modal.dismiss()
            self._modal = None

    def close_modals(self):
        """Called when the app leaves the game screen (e.g. Android back)."""
        self._close_modal()

    def _modal_view(self, content, height):
        modal = ModalView(size_hint=(0.94, None), height=height,
                          auto_dismiss=False,
                          background_color=rgba(LAPIS_DARK, 0.97))
        modal.add_widget(content)
        modal.open()
        self._modal = modal

    def _show_handover(self):
        self._close_modal()
        name = view_model.display_name(self.gm, self.gm.get_current_player())
        content = BoxLayout(orientation="vertical", padding=dp(16), spacing=dp(12))
        content.add_widget(AELabel(text=f"Pass the device to {name}",
                                   font_size=sp(19), bold=True, color=rgba(GOLD)))
        ready = EgyptButton(text="I'm ready", size_hint=(None, None),
                            size=(dp(200), dp(50)))
        ready.bind(on_release=lambda *_: self._dismiss_handover())
        content.add_widget(_center_row(ready, dp(50)))
        self._modal_view(content, dp(190))

    def _dismiss_handover(self):
        self._close_modal()
        self.handover = False
        self._refresh()
        if self.gm.get_current_player().is_ai():
            self._run_ai()

    def _show_result(self):
        self._result_shown = True
        title, reason, points, score = view_model.result_texts(self.gm)
        content = BoxLayout(orientation="vertical", padding=dp(16), spacing=dp(6))
        content.add_widget(AELabel(text=title, font_size=sp(21), bold=True,
                                   color=rgba(GOLD)))
        content.add_widget(AELabel(text=reason, font_size=sp(13),
                                   color=rgba(IVORY)))
        if points:
            content.add_widget(AELabel(text=points, font_size=sp(16), bold=True,
                                       color=rgba(GOLD_LIGHT)))
        content.add_widget(AELabel(text=score, font_size=sp(12),
                                   color=rgba(IVORY)))
        buttons = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        again = EgyptButton(
            text="New match" if self.gm.is_match_over() else "Play again",
            font_scale=0.9)
        again.bind(on_release=lambda *_: self._again())
        menu = EgyptButton(text="Main menu", font_scale=0.9)
        menu.bind(on_release=lambda *_: self._to_menu())
        buttons.add_widget(again)
        buttons.add_widget(menu)
        content.add_widget(buttons)
        self._modal_view(content, dp(280))

    def _again(self):
        self._close_modal()
        self._result_shown = False
        self._ai_ticks = 0
        self.selected = None
        if self.gm.is_match_over():
            self.gm.new_match()
        else:
            self.gm.new_round()
        if self.gm.game_mode == "pvp":
            self.handover = True
            self._refresh()
            self._show_handover()
        else:
            self._refresh()
            if self.gm.get_current_player().is_ai():
                self._run_ai()

    def _to_menu(self):
        self._close_modal()
        self.app.go_menu()
