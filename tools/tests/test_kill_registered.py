import os
import pathlib
import subprocess
import sys
import tempfile
import time
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / "shell/services/agents/kill-registered.sh"


def starttime(pid):
    return pathlib.Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[19]


class KillRegistered(unittest.TestCase):
    """The abort key's process sweep: only a process whose PID *and* start time match is signalled,
    so a stale PID file can never hit an unrelated process that reused the number."""

    def test_signals_registered_and_spares_reused_pid(self):
        with tempfile.TemporaryDirectory() as d:
            reg = subprocess.Popen(["sleep", "30"])
            other = subprocess.Popen(["sleep", "30"])
            try:
                pathlib.Path(d, f"{reg.pid}.pid").write_text(f"{reg.pid} {starttime(reg.pid)}\n")
                pathlib.Path(d, f"{other.pid}.pid").write_text(f"{other.pid} 1\n")      # stale: wrong start time
                pathlib.Path(d, "999999.pid").write_text("999999 5\n")                  # gone
                r = subprocess.run(["sh", str(SCRIPT), d, "KILL"], capture_output=True, text=True, timeout=10)
                self.assertEqual(r.returncode, 0, r.stderr)
                reg.wait(timeout=5)
                self.assertEqual(reg.returncode, -9)
                time.sleep(0.2)
                self.assertIsNone(other.poll(), "a process with a reused PID was killed")
                self.assertEqual(list(pathlib.Path(d).glob("*.pid")), [])                # KILL clears the registry
            finally:
                for p in (reg, other):
                    if p.poll() is None:
                        p.kill()

    def test_interrupt_keeps_registry(self):
        with tempfile.TemporaryDirectory() as d:
            p = subprocess.Popen([sys.executable, "-c", "import signal,time; signal.signal(signal.SIGINT, lambda *a: None); time.sleep(30)"])
            try:
                time.sleep(0.3)
                pathlib.Path(d, f"{p.pid}.pid").write_text(f"{p.pid} {starttime(p.pid)}\n")
                subprocess.run(["sh", str(SCRIPT), d, "INT"], check=True, timeout=10)
                self.assertTrue(pathlib.Path(d, f"{p.pid}.pid").exists())
            finally:
                p.kill()


if __name__ == "__main__":
    unittest.main()
