"""Kivy interface for the Android build of Domino-AI.

The package reuses the existing ``game`` and ``ai`` modules: the Kivy layer
only renders their state and forwards the player's actions - it never
re-implements rules. The Windows pygame application is untouched and keeps
its own entry point (main.py at the project root).
"""
