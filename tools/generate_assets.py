"""Generate the Domino-AI application icons.

The art is drawn procedurally with the game's own renderer (no external
image files), then written as:

- ``assets/icon.png``  - 512x512 PNG (Android / buildozer icon)
- ``assets/icon.ico``  - multi-size Windows icon (desktop shortcut, .exe)

Run from the project root:  python tools/generate_assets.py
"""
import io
import os
import struct
import sys
from pathlib import Path

os.environ.setdefault("SDL_VIDEODRIVER", "dummy")

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

import pygame  # noqa: E402

from gui import theme  # noqa: E402
from gui.components import draw_tile  # noqa: E402

MASTER = 512
ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)


def draw_icon(size=MASTER):
    """The Domino-AI identity: a domino tile with an ankh on a lapis field."""
    surface = pygame.Surface((size, size), pygame.SRCALPHA)
    radius = int(size * 0.18)

    body = theme.vertical_gradient((size, size), theme.LAPIS_LIGHT, theme.LAPIS_DARK)
    mask = pygame.Surface((size, size), pygame.SRCALPHA)
    pygame.draw.rect(mask, (255, 255, 255, 255), mask.get_rect(), border_radius=radius)
    body = body.convert_alpha()
    body.blit(mask, (0, 0), special_flags=pygame.BLEND_RGBA_MIN)
    surface.blit(body, (0, 0))

    pygame.draw.rect(surface, theme.GOLD, surface.get_rect(), max(3, size // 64),
                     border_radius=radius)
    inner = surface.get_rect().inflate(-size // 8, -size // 8)
    pygame.draw.rect(surface, theme.GOLD_DARK, inner, max(2, size // 128),
                     border_radius=max(4, radius - size // 16))

    # Domino tile (vertical, 5 | 3)
    tile = pygame.Rect(0, 0, int(size * 0.36), int(size * 0.60))
    tile.center = (size // 2, int(size * 0.47))
    draw_tile(surface, tile, 5, 3, horizontal=False)

    # Ankh brand mark under the tile
    theme.draw_ankh(surface, size // 2, int(size * 0.84), int(size * 0.12),
                    theme.GOLD_LIGHT, max(2, size // 128))
    return surface


def png_bytes(surface):
    buffer = io.BytesIO()
    pygame.image.save(surface, buffer, "frame.png")
    return buffer.getvalue()


def write_ico(path, frames):
    """Write an ICO file made of PNG entries (supported since Windows Vista)."""
    header = struct.pack("<HHH", 0, 1, len(frames))
    offset = 6 + 16 * len(frames)
    entries, blobs = b"", b""
    for size, data in frames:
        entries += struct.pack("<BBBBHHII", size % 256, size % 256, 0, 0, 1, 32,
                               len(data), offset)
        offset += len(data)
        blobs += data
    with open(path, "wb") as handle:
        handle.write(header + entries + blobs)


def main():
    pygame.init()
    pygame.display.set_mode((1, 1))
    theme.reset_font_cache()

    master = draw_icon()
    assets = ROOT / "assets"
    assets.mkdir(exist_ok=True)

    pygame.image.save(master, str(assets / "icon.png"))
    frames = [
        (size, png_bytes(pygame.transform.smoothscale(master, (size, size))))
        for size in ICO_SIZES
    ]
    write_ico(assets / "icon.ico", frames)
    pygame.quit()
    print(f"written: {assets / 'icon.png'}")
    print(f"written: {assets / 'icon.ico'} ({len(ICO_SIZES)} sizes)")


if __name__ == "__main__":
    main()
