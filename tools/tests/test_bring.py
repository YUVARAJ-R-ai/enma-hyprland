"""Which new windows go to Orca's desktop."""
import os
import pathlib
import subprocess
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "shell/modules/home"))
import bring  # noqa: E402


def win(address, pid, desk, cls="kitty"):
    return {"address": address, "pid": pid, "class": cls, "workspace": {"id": desk, "name": str(desk)}}


class Bring(unittest.TestCase):
    def moves(self, *clients, opened=("0xb",), marked=lambda pid: pid == 7):
        return bring.moves(list(clients), set(opened), marked)

    def test_an_agents_window_goes_to_orca(self):
        self.assertEqual(self.moves(win("0xa", 1, 3, "orca"), win("0xb", 7, 1)), [("0xb", "3")])

    def test_everything_else_stays(self):
        orca = win("0xa", 1, 3, "orca")
        self.assertEqual(self.moves(orca, win("0xb", 8, 1)), [])                      # the owner's own
        self.assertEqual(self.moves(orca, win("0xb", 7, 3)), [])                      # already there
        self.assertEqual(self.moves(win("0xb", 7, 1)), [])                            # Orca isn't open
        self.assertEqual(self.moves(orca, win("0xc", 7, 1), win("0xb", 7, 1)), [])    # a dialog of a program the owner uses here

    def test_the_mark_is_read_from_the_program(self):
        for env, want in (({"ORCA_PANE_KEY": "x"}, True), ({"ORCA": "x"}, False)):
            p = subprocess.Popen(["sh", "-c", "echo up; read x"], env={"PATH": os.environ["PATH"], **env}, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
            try:
                p.stdout.readline()   # it runs now, so its environment can be read
                self.assertEqual(bring.by_agent(p.pid), want)
            finally:
                p.kill()
                p.communicate()
        self.assertFalse(bring.by_agent(0))


if __name__ == "__main__":
    unittest.main()
