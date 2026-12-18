"""Double-click launcher for Domino-AI on Windows.

Runs the game with the current Python interpreter, from any working
directory: the project root is derived from this file's location.  Because
it is a .pyw file it starts with pythonw (no console window), so startup
failures are reported with a dialog box and written to domino_launcher.log
instead of being silently lost.
"""
import sys
import traceback
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LOG = ROOT / "domino_launcher.log"


def _show_error(message):
    """Report a startup failure - never fail silently."""
    try:
        import tkinter
        from tkinter import messagebox

        window = tkinter.Tk()
        window.withdraw()
        messagebox.showerror("Domino-AI", message)
        window.destroy()
    except Exception:
        pass
    try:
        LOG.write_text(message, encoding="utf-8")
    except OSError:
        pass


def main():
    sys.path.insert(0, str(ROOT))
    try:
        import pygame  # noqa: F401
    except ImportError:
        _show_error(
            "Domino-AI needs pygame and it is not installed for this Python.\n\n"
            f"Python: {sys.executable}\n\n"
            "Open a terminal and run:\n"
            "    python -m pip install -r requirements.txt"
        )
        return 1

    try:
        import main as domino
        domino.run_game()
    except SystemExit:
        raise
    except Exception:
        _show_error("Domino-AI crashed while starting:\n\n" + traceback.format_exc())
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
