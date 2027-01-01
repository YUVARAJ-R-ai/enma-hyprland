"""tools/pictures: what it decides, without opening a desktop."""
import importlib.machinery
import importlib.util
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
loader = importlib.machinery.SourceFileLoader("pictures", str(ROOT / "tools/pictures"))
P = importlib.util.module_from_spec(importlib.util.spec_from_loader("pictures", loader))
loader.exec_module(P)


class Pictures(unittest.TestCase):
    def test_a_rest_is_not_a_stutter(self):
        even = [i / 60 for i in range(30)]
        self.assertEqual(P.late(even), 0)
        self.assertEqual(P.late(even + [even[-1] + .05]), 1)
        self.assertEqual(P.late(even + [even[-1] + 2]), 0)

    def test_every_module_with_a_panel_is_photographed(self):
        steps = " ".join(" ".join(s["steps"]) for s in P.SCENES.values())
        for key in ("center", "cmdline", "quick", "music", "crew", "hunter", "keys", "storehouse", "telemetry", "phone", "display", "menu", "overview"):
            self.assertRegex(steps, rf"global:{key}\b")
        designs = json.loads((ROOT / "shell/modules/gate/module.json").read_text())["options"]["design"]["choices"]
        self.assertEqual([d for d in designs if f"lock-{d}" not in P.SCENES], [])


if __name__ == "__main__":
    unittest.main()
