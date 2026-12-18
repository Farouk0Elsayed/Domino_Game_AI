"""Menu screens of the Android UI: splash, main menu, difficulty, target, rules."""
from kivy.app import App
from kivy.metrics import dp, sp
from kivy.uix.boxlayout import BoxLayout
from kivy.uix.gridlayout import GridLayout
from kivy.uix.label import Label
from kivy.uix.screenmanager import Screen
from kivy.uix.scrollview import ScrollView
from kivy.uix.widget import Widget

from .palette import GOLD, IVORY, SAND, rgba
from .widgets import AELabel, AnkhWidget, DesertScene, EgyptButton, Frieze

LEVELS = ["medium", "hard"]
TARGET_SCORES = [80, 120, 150, 151, 180]
TARGET_LABELS = {
    80: "Quick match",
    120: "Short match",
    150: "Long match",
    151: "Classic dominoes",
    180: "Marathon",
}
RULES_TEXT = "\n\n".join([
    "Double-six set: 28 tiles, 7 tiles each, 14 in the boneyard.",
    "The highest double opens the first game.",
    "Match one open end of the chain with the same number.",
    "No move? Draw from the boneyard until you can play.",
    "Boneyard empty and no move? You pass.",
    "First to empty his hand wins the game.",
    "Blocked game: the lowest remaining points wins.",
    "Games repeat until someone reaches the total score (classic: 151).",
])


def _center_row(widget, height):
    """Put a fixed-size widget horizontally centred inside a vertical layout."""
    row = BoxLayout(size_hint_y=None, height=height)
    row.add_widget(Widget())
    row.add_widget(widget)
    row.add_widget(Widget())
    return row


class MenuScreen(Screen):
    """All menu states share one screen; the content is rebuilt per state."""

    def __init__(self, app, **kwargs):
        super().__init__(**kwargs)
        self.app = app
        self.state = "splash"
        self._pending = None
        self._was_landscape = True
        self.add_widget(DesertScene())
        self._content = BoxLayout(orientation="vertical")
        self.add_widget(self._content)
        self._rebuild()

    # ------------------------------------------------------------ layout
    def on_size(self, *args):
        if not self._content.children:
            return
        if (self.width > self.height) != self._was_landscape:
            self._rebuild()

    def _rebuild(self):
        self._was_landscape = self.width > self.height
        self._content.clear_widgets()
        self._content.add_widget(Frieze(size_hint_y=None, height=dp(34)))
        body = BoxLayout(orientation="vertical", padding=dp(14), spacing=dp(10))
        self._content.add_widget(body)
        self._content.add_widget(Frieze(size_hint_y=None, height=dp(34)))
        getattr(self, "_fill_" + self.state)(body)

    def _set_state(self, state):
        self.state = state
        self._rebuild()

    def show_main(self):
        self._pending = None
        self._set_state("main")

    def go_back(self):
        """Same navigation as the desktop menu's Back button."""
        if self.state == "target" and self._pending and self._pending.get("mode") == "pve":
            self._set_state("difficulty")
        elif self.state in ("target", "difficulty", "rules"):
            self._set_state("main")

    # ------------------------------------------------------------ content
    def _title_block(self, body, compact=False):
        ankh = AnkhWidget(size_hint=(None, None), size=(dp(64 if compact else 90),) * 2)
        body.add_widget(_center_row(ankh, dp(64 if compact else 90)))
        body.add_widget(AELabel(text="DOMINO", font_size=sp(40 if compact else 46),
                                bold=True, color=rgba(GOLD), size_hint_y=None,
                                height=dp(52)))
        body.add_widget(AELabel(text="Egyptian Edition", font_size=sp(16),
                                color=rgba(IVORY), size_hint_y=None, height=dp(24)))

    def _button(self, text, key, height=dp(52)):
        button = EgyptButton(text=text, size_hint_y=None, height=height)
        button.bind(on_release=lambda *_: self._on_button(key))
        return button

    def _fill_splash(self, body):
        spacer = Widget(size_hint_y=None, height=dp(18))
        body.add_widget(spacer)
        self._title_block(body)
        body.add_widget(Widget())
        body.add_widget(self._button("Start Game", "splash", dp(58)))
        body.add_widget(Widget(size_hint_y=None, height=dp(12)))

    def _fill_main(self, body):
        self._title_block(body, compact=True)
        body.add_widget(Widget(size_hint_y=None, height=dp(8)))
        for text, key in (("Player vs AI", "pve"), ("Player vs Player", "pvp"),
                          ("How to Play", "rules"), ("Exit", "exit")):
            body.add_widget(self._button(text, key))

    def _fill_difficulty(self, body):
        body.add_widget(AELabel(text="Choose the difficulty", font_size=sp(24),
                                bold=True, color=rgba(GOLD), size_hint_y=None,
                                height=dp(44)))
        body.add_widget(Widget(size_hint_y=None, height=dp(4)))
        body.add_widget(self._button("Medium", "medium"))
        body.add_widget(self._button("Hard", "hard"))
        body.add_widget(Widget())
        body.add_widget(self._button("Back", "back", dp(48)))

    def _fill_target(self, body):
        body.add_widget(AELabel(text="Choose the total score", font_size=sp(24),
                                bold=True, color=rgba(GOLD), size_hint_y=None,
                                height=dp(44)))
        body.add_widget(AELabel(text="Rounds repeat until a player reaches this score",
                                font_size=sp(13), color=rgba(SAND), size_hint_y=None,
                                height=dp(22)))
        columns = 5 if self.width >= dp(900) else 2
        grid = GridLayout(cols=columns, spacing=dp(8), size_hint_y=None)
        grid.bind(minimum_height=grid.setter("height"))
        for score in TARGET_SCORES:
            button = self._button(f"{score}\n{TARGET_LABELS[score]}", f"target_{score}",
                                  dp(58))
            grid.add_widget(button)
        body.add_widget(grid)
        body.add_widget(Widget())
        body.add_widget(self._button("Back", "back", dp(48)))

    def _fill_rules(self, body):
        body.add_widget(AELabel(text="How to Play", font_size=sp(24), bold=True,
                                color=rgba(GOLD), size_hint_y=None, height=dp(44)))
        scroll = ScrollView(size_hint_y=1)
        label = Label(text=RULES_TEXT, font_size=sp(14), color=rgba(IVORY),
                      size_hint_y=None, halign="center", valign="top")
        label.bind(width=lambda *_: setattr(label, "text_size",
                                            (label.width - dp(16), None)))
        label.bind(texture_size=lambda *_: setattr(label, "height",
                                                   label.texture_size[1] + dp(8)))
        scroll.add_widget(label)
        body.add_widget(scroll)
        body.add_widget(self._button("Back", "back", dp(48)))

    # ------------------------------------------------------------- events
    def _on_button(self, key):
        if key == "splash":
            self._set_state("main")
        elif key == "pve":
            self._pending = {"mode": "pve", "difficulty": None}
            self._set_state("difficulty")
        elif key == "pvp":
            self._pending = {"mode": "pvp", "difficulty": None}
            self._set_state("target")
        elif key == "rules":
            self._set_state("rules")
        elif key == "exit":
            App.get_running_app().stop()
        elif key == "back":
            self.go_back()
        elif key in LEVELS:
            self._pending = {"mode": "pve", "difficulty": key}
            self._set_state("target")
        elif key.startswith("target_"):
            pending = self._pending or {"mode": "pvp", "difficulty": None}
            self.app.start_game(pending.get("mode", "pvp"),
                                pending.get("difficulty"),
                                int(key.split("_")[1]))
