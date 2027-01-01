"""The world checker ships with the shell (the theme engine needs it too): one copy, loaded from there."""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "shell/services/themes"))
from worldcheck import *  # noqa: E402,F401,F403
