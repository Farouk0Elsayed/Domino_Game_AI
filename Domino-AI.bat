@echo off
rem Console launcher for Domino-AI (fallback when no desktop shortcut is used).
rem Finds Python on PATH, checks pygame and starts the game from this folder.
setlocal
cd /d "%~dp0"

set "PY="
where py >nul 2>nul && set "PY=py -3"
if not defined PY (
    where python >nul 2>nul && set "PY=python"
)
if not defined PY (
    echo Python 3 was not found on PATH.
    echo Install Python from https://www.python.org/ and try again.
    pause
    exit /b 1
)

%PY% -c "import pygame" >nul 2>nul
if errorlevel 1 (
    echo pygame is not installed for this Python.
    echo Run:  python -m pip install -r requirements.txt
    pause
    exit /b 1
)

%PY% main.py
if errorlevel 1 (
    echo.
    echo Domino-AI exited with an error (see the message above).
    pause
)
endlocal
