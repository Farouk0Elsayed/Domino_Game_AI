"""Touch / platform compatibility helpers.

Android delivers taps as ``FINGER*`` events (with normalised 0..1
coordinates) while the whole GUI is written around mouse events.  Instead
of duplicating every click handler, finger events are converted into the
equivalent mouse events here, so touch and mouse share one code path.
"""
import os
import sys

import pygame


def is_android():
    """True when running inside an Android APK built with python-for-android."""
    return (
        sys.platform == "android"
        or "ANDROID_ARGUMENT" in os.environ
        or hasattr(sys, "getandroidapilevel")
    )


def is_touch_event(event):
    return event.type in (pygame.FINGERDOWN, pygame.FINGERMOTION, pygame.FINGERUP)


def normalize_touch_event(event, size):
    """Return the mouse event equivalent to a finger event.

    Non-touch events are returned unchanged.  Finger coordinates are
    normalised (0..1) in SDL, so they are multiplied by the surface size.
    """
    if not is_touch_event(event):
        return event
    width, height = size
    pos = (int(event.x * width), int(event.y * height))
    if event.type == pygame.FINGERDOWN:
        return pygame.event.Event(pygame.MOUSEBUTTONDOWN, {"button": 1, "pos": pos})
    if event.type == pygame.FINGERUP:
        return pygame.event.Event(pygame.MOUSEBUTTONUP, {"button": 1, "pos": pos})
    return pygame.event.Event(
        pygame.MOUSEMOTION, {"pos": pos, "rel": (0, 0), "buttons": (1, 0, 0)}
    )
