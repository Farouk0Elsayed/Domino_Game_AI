"""Egyptian colour palette of the Android interface (RGB 0-255 tuples).

The values are the same ones the Windows GUI uses (gui/theme.py). The Kivy
layer keeps its own copy because gui/theme.py imports pygame, which is not
part of the Android package.
"""

GOLD = (212, 175, 55)
GOLD_LIGHT = (245, 215, 110)
GOLD_DARK = (150, 115, 25)
LAPIS = (24, 52, 112)
LAPIS_DARK = (12, 28, 70)
LAPIS_LIGHT = (45, 90, 170)
TURQUOISE = (38, 166, 154)
CARNELIAN = (178, 58, 38)
SAND = (232, 211, 162)
SAND_DARK = (196, 165, 110)
IVORY = (250, 244, 224)
BLACK = (24, 20, 16)
WHITE = (255, 255, 255)
FELT_TOP = (24, 98, 122)
FELT_BOTTOM = (10, 50, 78)


def rgba(color, alpha=1.0):
    """Kivy colour tuple (0..1 floats) from an RGB 0-255 tuple."""
    return (color[0] / 255.0, color[1] / 255.0, color[2] / 255.0, alpha)
