import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "shell/services/apps"))
import icons


class IconTests(unittest.TestCase):
    def test_theme_first_then_hicolor_then_pixmaps(self):
        with tempfile.TemporaryDirectory() as d:
            root = pathlib.Path(d)
            for f in ("icons/Papirus/64x64/apps/kitty.svg", "icons/Papirus/128x128/apps/kitty.svg", "icons/hicolor/scalable/apps/kitty.svg",
                      "icons/hicolor/48x48/apps/orca.png", "icons/hicolor/256x256/apps/orca.png", "icons/breeze/apps/64/odd.svg", "pixmaps/old.xpm", "own.png"):
                (root / f).parent.mkdir(parents=True, exist_ok=True)
                (root / f).touch()
            own = str(root / "own.png")
            got = icons.find(["kitty", "orca", "odd", "old.xpm", own, "missing", ""], [d, d + "/none"], "Papirus-Dark")
            self.assertEqual({k: v.removeprefix(d + "/") for k, v in got.items()}, {
                "kitty": "icons/Papirus/128x128/apps/kitty.svg", "orca": "icons/hicolor/256x256/apps/orca.png",
                "odd": "icons/breeze/apps/64/odd.svg", "old.xpm": "pixmaps/old.xpm", own: "own.png"})


if __name__ == "__main__":
    unittest.main()
