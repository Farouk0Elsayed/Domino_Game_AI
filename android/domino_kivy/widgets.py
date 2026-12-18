"""Reusable Kivy widgets reproducing the Egyptian visual identity.

The look follows the Windows GUI (lapis lazuli, gold frames, ivory domino
tiles with coloured pips), rebuilt with Kivy canvas instructions so the
Android version keeps the same visual language.
"""
from kivy.graphics import (
    Color,
    Ellipse,
    Line,
    Quad,
    Rectangle,
    RoundedRectangle,
)
from kivy.metrics import dp, sp
from kivy.properties import BooleanProperty, NumericProperty
from kivy.uix.behaviors import ButtonBehavior
from kivy.uix.boxlayout import BoxLayout
from kivy.uix.label import Label
from kivy.uix.widget import Widget

from .palette import (
    BLACK,
    CARNELIAN,
    FELT_BOTTOM,
    FELT_TOP,
    GOLD,
    GOLD_DARK,
    GOLD_LIGHT,
    IVORY,
    LAPIS,
    LAPIS_DARK,
    LAPIS_LIGHT,
    SAND_DARK,
    rgba,
)

# Pip positions on a 3x3 grid (col, row) for each number - same pattern as
# the desktop renderer (gui/components.py).
PIP_GRID = {
    0: [],
    1: [(1, 1)],
    2: [(0, 0), (2, 2)],
    3: [(0, 0), (1, 1), (2, 2)],
    4: [(0, 0), (2, 0), (0, 2), (2, 2)],
    5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)],
    6: [(0, 0), (0, 1), (0, 2), (2, 0), (2, 1), (2, 2)],
}

PIP_COLORS = {
    1: CARNELIAN,
    2: LAPIS,
    3: (20, 120, 110),
    4: LAPIS_DARK,
    5: CARNELIAN,
    6: BLACK,
}


class AELabel(Label):
    """Label that aligns/wraps its text to its own width."""

    def __init__(self, **kwargs):
        kwargs.setdefault("valign", "middle")
        super().__init__(**kwargs)
        self.bind(size=lambda *_: setattr(self, "text_size", (self.width, self.height)))


class EgyptButton(ButtonBehavior, Label):
    """Lapis button with a gold frame, like the desktop GUI buttons."""

    def __init__(self, text="", font_scale=1.0, **kwargs):
        kwargs.setdefault("font_size", sp(17) * font_scale)
        kwargs.setdefault("bold", True)
        kwargs.setdefault("color", rgba(IVORY))
        kwargs.setdefault("halign", "center")
        kwargs.setdefault("valign", "middle")
        super().__init__(text=text, **kwargs)
        with self.canvas.before:
            self._bg_color = Color(*rgba(LAPIS))
            self._bg = RoundedRectangle(radius=[dp(10)])
            self._frame_color = Color(*rgba(GOLD))
            self._frame = Line(width=1.5)
        self.bind(pos=self._sync, size=self._sync, state=self._on_state,
                  disabled=self._on_disabled)
        self._sync()

    def _sync(self, *args):
        self._bg.pos = self.pos
        self._bg.size = self.size
        self._frame.rounded_rectangle = (self.x, self.y, self.width, self.height, dp(10))
        self.text_size = (max(1, self.width - dp(10)), self.height)

    def _on_state(self, *args):
        self._bg_color.rgba = (rgba(LAPIS_LIGHT) if self.state == "down"
                              else rgba(LAPIS))

    def _on_disabled(self, *args):
        self.opacity = 0.4 if self.disabled else 1.0


class TileWidget(ButtonBehavior, Widget):
    """One domino tile drawn like the desktop version.

    Ivory face, gold frame and coloured pips; ``horizontal`` lays the two
    halves side by side, otherwise top/bottom (used for doubles on the
    board, like real tiles standing upright).
    """

    first = NumericProperty(0)
    second = NumericProperty(0)
    horizontal = BooleanProperty(True)
    dim = BooleanProperty(False)
    highlight = BooleanProperty(False)

    def __init__(self, values=(0, 0), horizontal=True, **kwargs):
        super().__init__(**kwargs)
        self.first, self.second = values
        self.horizontal = horizontal
        with self.canvas:
            self._shadow_color = Color(0, 0, 0, 0.35)
            self._shadow = RoundedRectangle(radius=[dp(5)])
            self._glow_color = Color(*rgba(GOLD_LIGHT, 0))
            self._glow = Line(width=dp(2))
            self._face_color = Color(*rgba(IVORY))
            self._face = RoundedRectangle(radius=[dp(5)])
            self._frame_color = Color(*rgba(GOLD))
            self._frame = Line(width=1.3)
            self._divider_color = Color(*rgba(GOLD_DARK))
            self._divider = Line(width=1)
            self._pip_colors = []
            self._pips = []
            for _ in range(12):
                self._pip_colors.append(Color(0, 0, 0, 0))
                self._pips.append(Ellipse(size=(0, 0)))
            self._veil_color = Color(0, 0, 0, 0)
            self._veil = RoundedRectangle(radius=[dp(5)])
        self.bind(pos=self._redraw, size=self._redraw, first=self._redraw,
                  second=self._redraw, horizontal=self._redraw,
                  dim=self._redraw, highlight=self._redraw)
        self._redraw()

    def _redraw(self, *args):
        x, y = self.pos
        w, h = self.size
        if w < 2 or h < 2:
            return
        shadow = max(1, dp(2))
        self._shadow.pos = (x + shadow, y - shadow)
        self._shadow.size = (w, h)
        self._face.pos = (x, y)
        self._face.size = (w, h)
        self._frame.rounded_rectangle = (x, y, w, h, dp(5))
        self._glow.rounded_rectangle = (x - dp(2), y - dp(2), w + dp(4), h + dp(4), dp(7))
        self._glow_color.a = 1.0 if self.highlight else 0.0

        if self.horizontal:
            self._divider.points = [x + w / 2, y + 3, x + w / 2, y + h - 3]
            halves = ((x, y, w / 2, h), (x + w / 2, y, w / 2, h))
        else:
            self._divider.points = [x + 3, y + h / 2, x + w - 3, y + h / 2]
            halves = ((x, y, w, h / 2), (x, y + h / 2, w, h / 2))

        pips = []
        for (hx, hy, hw, hh), number in zip(halves, (self.first, self.second)):
            cell = min(hw, hh) / 3.3
            radius = max(1.0, cell * 0.2)
            ox = hx + hw / 2 - cell
            oy = hy + hh / 2 - cell
            for col, row in PIP_GRID.get(number, []):
                pips.append((PIP_COLORS[number],
                             (ox + col * cell, oy + row * cell), radius))

        for i, (color, center, radius) in enumerate(pips[:12]):
            self._pip_colors[i].rgba = rgba(color)
            self._pips[i].pos = (center[0] - radius, center[1] - radius)
            self._pips[i].size = (radius * 2, radius * 2)
        for i in range(len(pips), 12):
            self._pip_colors[i].rgba = (0, 0, 0, 0)
            self._pips[i].size = (0, 0)

        self._veil.pos = (x, y)
        self._veil.size = (w, h)
        self._veil_color.rgba = (rgba((10, 10, 30), 0.55) if self.dim
                                else (0, 0, 0, 0))


class Frieze(Widget):
    """Decorative Egyptian band: gold lines and repeating ankhs."""

    MAX_MOTIFS = 40

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        with self.canvas:
            self._base_color = Color(*rgba(LAPIS_DARK))
            self._base = Rectangle()
            self._line_color = Color(*rgba(GOLD))
            self._top_line = Line(width=1.5)
            self._bottom_line = Line(width=1.5)
            self._motif_color = Color(*rgba(GOLD))
            self._loops = [Line(width=1.2) for _ in range(self.MAX_MOTIFS)]
            self._crosses = [Line(width=1.2) for _ in range(self.MAX_MOTIFS)]
        self.bind(pos=self._redraw, size=self._redraw)
        self._redraw()

    def _redraw(self, *args):
        x, y = self.pos
        w, h = self.size
        if w < 2 or h < 2:
            return
        self._base.pos = (x, y)
        self._base.size = (w, h)
        self._top_line.points = [x, y + h - 3, x + w, y + h - 3]
        self._bottom_line.points = [x, y + 3, x + w, y + 3]
        step = max(dp(36), h * 1.5)
        count = min(int(w // step), self.MAX_MOTIFS)
        r = max(1.5, h * 0.14)
        for i in range(self.MAX_MOTIFS):
            loop, cross = self._loops[i], self._crosses[i]
            if i >= count:
                loop.circle = (-10, -10, 0.1)
                cross.points = []
                continue
            cx = x + step / 2 + i * step
            cy = y + h / 2
            loop.circle = (cx, cy + r * 0.8, r)
            cross.points = [
                cx, cy - r * 0.2, cx, cy + h * 0.30,
                cx - h * 0.20, cy + h * 0.06, cx + h * 0.20, cy + h * 0.06,
            ]


class AnkhWidget(Widget):
    """The ankh (symbol of life) drawn large, as a brand mark."""

    def __init__(self, color=GOLD, **kwargs):
        super().__init__(**kwargs)
        with self.canvas:
            Color(*rgba(color))
            self._loop = Line(width=dp(3))
            self._stem = Line(width=dp(3))
            self._arms = Line(width=dp(3))
        self.bind(pos=self._redraw, size=self._redraw)
        self._redraw()

    def _redraw(self, *args):
        x, y = self.pos
        w, h = self.size
        if w < 2 or h < 2:
            return
        size = min(w, h)
        cx, cy = x + w / 2, y + h / 2
        r = size * 0.22
        self._loop.circle = (cx, cy + size * 0.22, r)
        self._stem.points = [cx, cy + size * 0.22 - r, cx, cy - size * 0.42]
        self._arms.points = [cx - size * 0.26, cy - size * 0.02,
                             cx + size * 0.26, cy - size * 0.02]


class FeltArea(BoxLayout):
    """Container with the felt-table look (rounded rectangle + gold frame)."""

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        with self.canvas.before:
            self._felt_color = Color(*rgba(FELT_BOTTOM))
            self._felt = RoundedRectangle(radius=[dp(14)])
            self._inner_color = Color(*rgba(FELT_TOP, 0.30))
            self._inner = RoundedRectangle(radius=[dp(12)])
            self._frame_color = Color(*rgba(GOLD))
            self._frame = Line(width=1.6)
        self.bind(pos=self._sync, size=self._sync)
        self._sync()

    def _sync(self, *args):
        self._felt.pos = self.pos
        self._felt.size = self.size
        self._inner.pos = (self.x + dp(4), self.y + dp(4))
        self._inner.size = (max(0, self.width - dp(8)), max(0, self.height - dp(8)))
        self._frame.rounded_rectangle = (self.x, self.y, self.width, self.height, dp(14))


class DesertScene(Widget):
    """Menu background: desert sunset, sun, pyramids, sand and the Nile."""

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        with self.canvas:
            self._sky_color = Color(*rgba((20, 30, 80)))
            self._sky = Rectangle()
            self._horizon_color = Color(*rgba((236, 160, 80)))
            self._horizon = Rectangle()
            self._sun_color = Color(*rgba((255, 226, 140)))
            self._sun = Ellipse()
            self._sand_color = Color(*rgba(SAND_DARK))
            self._sand = Rectangle()
            self._pyramid_color = Color(*rgba((170, 130, 75)))
            self._pyramid = Quad()
            self._pyramid2_color = Color(*rgba((150, 112, 62)))
            self._pyramid2 = Quad()
            self._nile_color = Color(*rgba((30, 100, 145)))
            self._nile = Rectangle()
            self._wave_color = Color(*rgba((150, 210, 220)))
            self._waves = [Line(width=1) for _ in range(3)]
        self.bind(pos=self._redraw, size=self._redraw)
        self._redraw()

    def _redraw(self, *args):
        x, y = self.pos
        w, h = self.size
        if w < 2 or h < 2:
            return
        sky_h = h * 0.66
        self._sky.pos = (x, y + h - sky_h)
        self._sky.size = (w, sky_h)
        self._horizon.pos = (x, y + h - sky_h)
        self._horizon.size = (w, sky_h * 0.35)
        sun = min(w, h) * 0.14
        self._sun.pos = (x + w * 0.72 - sun / 2, y + h * 0.52 - sun / 2)
        self._sun.size = (sun, sun)
        self._sand.pos = (x, y)
        self._sand.size = (w, h * 0.34)
        base = y + h * 0.33
        for quad, cx, bw, bh in (
            (self._pyramid, 0.30, w * 0.34, h * 0.30),
            (self._pyramid2, 0.12, w * 0.22, h * 0.18),
        ):
            left = x + w * cx - bw / 2
            apex = (left + bw / 2, base + bh)
            quad.points = [left, base, *apex, left + bw, base, *apex]
        nile_h = h * 0.16
        self._nile.pos = (x, y)
        self._nile.size = (w, nile_h)
        for i, wave in enumerate(self._waves):
            wy = y + nile_h * 0.35 + i * nile_h * 0.20
            pts = []
            for px in range(0, int(w), max(6, int(w / 90))):
                pts.extend([x + px, wy + (dp(2) if (px // 8) % 2 else -dp(2))])
            wave.points = pts
