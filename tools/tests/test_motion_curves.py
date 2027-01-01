import json
import pathlib
import unittest

CURVES = pathlib.Path(__file__).resolve().parents[2] / "shell/modules/motion/curves.json"


class MotionCurves(unittest.TestCase):
    """The shipped curve table (spec 5.7): one source for Nix login defaults and the live switch."""

    def setUp(self):
        self.t = json.loads(CURVES.read_text())

    def test_variants(self):
        self.assertEqual(sorted(self.t), ["glide", "snap", "weight"])

    def test_snap_values(self):
        s = self.t["snap"]
        self.assertIn("snap,0.2,1.25,0.3,1", s["bezier"])
        self.assertIn("windows,1,2.5,snap,popin 88%", s["animation"])
        self.assertIn("windowsMove,1,2.5,snap", s["animation"])

    def test_glide_is_dynamic_without_loop(self):
        g = self.t["glide"]
        self.assertIn("wind,0.05,0.9,0.1,1.05", g["bezier"])
        self.assertIn("windows,1,6,wind,slide", g["animation"])

    def test_weight_values(self):
        w = self.t["weight"]
        self.assertIn("weight,0.4,0,0.2,1", w["bezier"])
        self.assertIn("windows,1,3.8,weight,slide bottom", w["animation"])

    def test_same_animations_in_every_variant(self):
        # Live switching can't unset a keyword, so every variant must set the same names.
        names = {v: sorted(a.split(",")[0] for a in d["animation"]) for v, d in self.t.items()}
        self.assertEqual(len({tuple(n) for n in names.values()}), 1, names)

    def test_no_loop_and_borderangle_off(self):
        for v, d in self.t.items():
            for a in d["animation"]:
                self.assertNotIn("loop", a, v)
            self.assertIn("borderangle,0", d["animation"], v)

    def test_beziers_used_are_defined(self):
        builtin = {"default", "linear"}
        for v, d in self.t.items():
            defined = {b.split(",")[0] for b in d["bezier"]} | builtin
            for a in d["animation"]:
                parts = a.split(",")
                if len(parts) >= 4:
                    self.assertIn(parts[3], defined, f"{v}: {a}")
