import contextlib
import importlib.machinery
import importlib.util
import io
import struct
import unittest
from pathlib import Path

loader = importlib.machinery.SourceFileLoader("finger_scan", str(Path(__file__).parents[1] / "finger-scan"))
scan = importlib.util.module_from_spec(importlib.util.spec_from_loader("finger_scan", loader))
loader.exec_module(scan)


class Pretend:
    """A sensor whose finger stays for some pictures, then is lifted. Pictures come in pieces, as over real USB."""
    def __init__(self, touches):
        self.touches, self.left, self.answers, self.image = list(touches), 0, [], b""

    def send(self, a, b):
        if (a, b) == (0x00, 0x0C): self.answers = [bytes([79, 0, 79, 0])]
        elif (a, b) in ((0x40, 0x19), (0x40, 0x13)): self.answers = [b"\x01\x70"]
        elif (a, b) == (0x00, 0x0B): self.answers = []
        elif (a, b) == (0x00, 0x09): self.image = struct.pack("<6400H", *[4000 + (900 if self.left and i % 9 < 4 else i % 7) for i in range(6400)])
        elif (a, b) == (0x40, 0x3F):
            if self.left: self.left -= 1
            elif self.touches: self.left = self.touches.pop(0)
            self.answers = [b"\x55"] if self.left else []

    def get(self, ep, n, ms):
        if ep == scan.PICTURE:
            got, self.image = self.image[:min(n, 5000)], self.image[min(n, 5000):]
            return got or None
        return self.answers.pop(0) if self.answers else None


class Session(unittest.TestCase):
    def go(self, touches, fingers):
        files = {}
        with contextlib.redirect_stdout(io.StringIO()):
            ok = scan.session(scan.Sensor(Pretend(touches)), files.__setitem__, fingers, wait=0)
        return ok, files

    def test_every_touch_is_saved_whole(self):
        ok, files = self.go([3, 9], [("a", "A", 2)])
        self.assertTrue(ok)
        raw = {n: len(d) for n, d in files.items() if n.startswith("a-")}
        self.assertEqual(set(raw.values()), {scan.FRAME})
        self.assertEqual(sorted(raw), ["a-00-0.raw", "a-00-1.raw", "a-00-2.raw"] + [f"a-01-{i}.raw" for i in range(5)])   # at most five
        self.assertGreater(scan.contrast(files["a-00-0.raw"]), 10 * scan.contrast(files["empty-0.raw"]))

    def test_gives_up_when_nobody_touches(self):
        self.assertFalse(self.go([], [("a", "A", 2)])[0])


if __name__ == "__main__":
    unittest.main()
