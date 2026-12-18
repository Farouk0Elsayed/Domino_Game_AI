"""Centralised resource paths.

Assets are always located relative to the application itself, never to
the process working directory, so the game starts correctly from any
folder and from every packaging format:

- Python source checkout: the project directory.
- PyInstaller executable: the temporary extraction directory
  (``sys._MEIPASS``).
- Android APK (python-for-android): the app directory, which keeps the
  same layout as the source checkout.
"""
import os
import sys


def base_dir():
    """Directory that holds the bundled resources for the current runtime."""
    if getattr(sys, "frozen", False) and hasattr(sys, "_MEIPASS"):
        return sys._MEIPASS
    return os.path.dirname(os.path.abspath(__file__))


def resource_path(*parts):
    """Absolute path of a bundled resource (e.g. resource_path("assets", "icon.png"))."""
    return os.path.join(base_dir(), *parts)
