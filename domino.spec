# -*- mode: python ; coding: utf-8 -*-
# PyInstaller build configuration for Domino-AI (Windows).
#
# Build:   pyinstaller domino.spec
# Output:  dist/Domino-AI.exe   (single file, no console window)
#
# The assets folder is bundled next to the code; resources.py resolves it
# through sys._MEIPASS when the game runs frozen.

a = Analysis(
    ["main.py"],
    pathex=[],
    binaries=[],
    datas=[("assets", "assets")],
    hiddenimports=[],
    hookspath=[],
    runtime_hooks=[],
    # Optional text-shaping packages that the GUI does not use.
    excludes=["arabic_reshaper", "bidi"],
    noarchive=False,
)
pyz = PYZ(a.pure)

exe = EXE(
    pyz,
    a.scripts,
    a.binaries,
    a.datas,
    [],
    name="Domino-AI",
    debug=False,
    bootloader_ignore_signals=False,
    strip=False,
    upx=False,
    console=False,           # graphical app: no console window
    icon="assets/icon.ico",
)
