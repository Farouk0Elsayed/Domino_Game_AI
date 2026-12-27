"""Regenerate the Android launcher icons from the repository icon.

Usage (from the repository root):
    python mobile/domino_ai/tool/generate_android_icons.py

The source is the shared 512x512 ``assets/icon.png`` (the same artwork used
for the Windows shortcut / executable). Legacy mipmaps are plain resizes;
the adaptive-icon foreground keeps the tile inside Android's 66/108 safe
zone and relies on ``@color/ic_launcher_background`` (lapis dark) behind it.
"""
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[2]
SOURCE = REPO_ROOT / "assets" / "icon.png"
RES = HERE.parent / "android" / "app" / "src" / "main" / "res"

LEGACY = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}
FOREGROUND = {
    "mdpi": 108,
    "hdpi": 162,
    "xhdpi": 216,
    "xxhdpi": 324,
    "xxxhdpi": 432,
}


def resized(image: Image.Image, size: int) -> Image.Image:
    return image.resize((size, size), Image.Resampling.LANCZOS)


def main() -> None:
    icon = Image.open(SOURCE).convert("RGBA")
    if icon.size != (512, 512):
        raise SystemExit(f"expected a 512x512 icon, got {icon.size}")

    for density, size in LEGACY.items():
        target = RES / f"mipmap-{density}" / "ic_launcher.png"
        target.parent.mkdir(parents=True, exist_ok=True)
        resized(icon, size).save(target, optimize=True)

    for density, canvas_size in FOREGROUND.items():
        target = RES / f"mipmap-{density}" / "ic_launcher_foreground.png"
        target.parent.mkdir(parents=True, exist_ok=True)
        artwork = round(canvas_size * 66 / 108)
        canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
        offset = (canvas_size - artwork) // 2
        canvas.alpha_composite(resized(icon, artwork), (offset, offset))
        canvas.save(target, optimize=True)

    print("Android icons regenerated from", SOURCE)


if __name__ == "__main__":
    main()
