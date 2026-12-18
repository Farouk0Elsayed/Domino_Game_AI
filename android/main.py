"""Android entry point of Domino-AI (Kivy interface).

The Windows game keeps its own pygame entry point (main.py at the project
root); this file is only used by the Android package assembled by
tools/stage_android.py.
"""
from domino_kivy.app import DominoApp

if __name__ == "__main__":
    DominoApp().run()
