"""Assemble the Android package directory used by Buildozer.

The Windows pygame application lives at the project root; the Android
version is a Kivy interface on top of the same ``game``/``ai`` modules.
This script copies exactly what the Android package needs (Kivy UI, shared
game logic, icon, Buildozer spec) into one staging directory, so Buildozer
always builds a self-contained, reproducible package and the two GUIs never
interfere.

Usage:  python tools/stage_android.py [--output build/android_staging]
"""
import argparse
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# Modules shared with the Windows game - copied verbatim, never forked.
SHARED_PACKAGES = ("game", "ai")


def stage(output=None):
    """(Re)create the Android staging directory and return its path."""
    destination = Path(output) if output else ROOT / "build" / "android_staging"
    if destination.exists():
        shutil.rmtree(destination)
    destination.mkdir(parents=True)

    ignore = shutil.ignore_patterns("__pycache__", "*.pyc")
    shutil.copy2(ROOT / "android" / "main.py", destination / "main.py")
    shutil.copy2(ROOT / "android" / "buildozer.spec", destination / "buildozer.spec")
    shutil.copytree(ROOT / "android" / "domino_kivy",
                    destination / "domino_kivy", ignore=ignore)
    for name in SHARED_PACKAGES:
        shutil.copytree(ROOT / name, destination / name, ignore=ignore)

    assets = destination / "assets"
    assets.mkdir()
    shutil.copy2(ROOT / "assets" / "icon.png", assets / "icon.png")
    fonts = ROOT / "assets" / "fonts"
    if fonts.is_dir():
        shutil.copytree(fonts, assets / "fonts", ignore=ignore)

    files = [p for p in destination.rglob("*") if p.is_file()]
    print(f"staged {len(files)} files in {destination}")
    return destination


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Stage the Android package.")
    parser.add_argument("--output", help="destination directory")
    stage(parser.parse_args().output)
