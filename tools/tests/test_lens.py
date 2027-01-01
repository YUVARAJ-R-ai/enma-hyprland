import importlib.util
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

LENS = pathlib.Path(__file__).resolve().parents[2] / "shell/services/web/lens.py"
spec = importlib.util.spec_from_file_location("lens", LENS)
lens = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lens)
PNG = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + (640).to_bytes(4, "big") + (480).to_bytes(4, "big")


class LensTests(unittest.TestCase):
    def run_with(self, slurp):
        """The real script with pretend slurp, grim and Chrome; returns what Chrome was given and what is left behind."""
        with tempfile.TemporaryDirectory() as d:
            d = pathlib.Path(d)
            (d / "shot").write_bytes(PNG)
            for name, body in {"slurp": slurp, "grim": f'echo "$@" > {d}/grim-args; cat {d}/shot',
                               "chrome": f'f="${{1#--app=file://}}"; stat -c %a "$f" > {d}/mode; cat "$f" > {d}/seen'}.items():
                (d / name).write_text(f"#!/bin/sh\n{body}\n")
                (d / name).chmod(0o755)
            subprocess.run([sys.executable, LENS, str(d / "chrome"), "#101010", "#eeeeee"], check=True,
                           env={"PATH": f"{d}:{os.environ['PATH']}", "XDG_RUNTIME_DIR": str(d), "OS_RISE_LENS_KEEP": "1"})
            read = lambda n: (d / n).read_text().strip() if (d / n).exists() else None
            return read("seen"), read("mode"), read("grim-args"), list(d.glob("os-rise/*"))

    def test_sends_only_the_chosen_part_and_leaves_nothing(self):
        seen, mode, grim, left = self.run_with("echo '10,20 640x480'")
        self.assertEqual(grim, "-g 10,20 640x480 -")
        self.assertIn('action="https://lens.google.com/v3/upload?', seen)
        self.assertIn('value="640,480"', seen)
        self.assertEqual(mode, "600")
        self.assertEqual(left, [])

    def test_escape_sends_nothing(self):
        seen, _, grim, left = self.run_with("exit 1")
        self.assertEqual((seen, grim, left), (None, None, []))
