import hashlib
import importlib.util
import os
import pathlib
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("videos", pathlib.Path(__file__).resolve().parents[2] / "shell/services/library/videos.py")
videos = importlib.util.module_from_spec(spec)
spec.loader.exec_module(videos)


class VideoTests(unittest.TestCase):
    def test_started_first_then_newest(self):
        with tempfile.TemporaryDirectory() as d:
            d = pathlib.Path(d)
            (d / "v/show").mkdir(parents=True)
            (d / "later").mkdir()
            for i, name in enumerate(["old.mkv", "show/new.MP4", "note.txt", ".hidden.mkv", "started.webm"]):
                (d / "v" / name).write_text("")
                os.utime(d / "v" / name, (i, i))
            os.utime(d / "v/started.webm", (0, 0))
            key = hashlib.md5(str(d / "v/started.webm").encode()).hexdigest().upper()
            (d / "later" / key).write_text("# comment\nstart=61.5\n")
            got = videos.find([str(d / "v"), str(d / "missing")], d / "later")
            self.assertEqual([(v["name"], v["at"]) for v in got], [("started", 61.5), ("new", 0), ("old", 0)])
