import json
import os
import pathlib
import socket
import subprocess
import sys
import tempfile
import time
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / "shell/services/iot/iot-listen.py"


def free_udp_port():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.bind(("127.0.0.1", 0))
    port = s.getsockname()[1]
    s.close()
    return port


class IotListenTests(unittest.TestCase):
    def test_records_kinesis_nodes_and_ignores_junk(self):
        with tempfile.TemporaryDirectory() as d:
            out = pathlib.Path(d) / "iot.json"
            port = free_udp_port()
            p = subprocess.Popen([sys.executable, str(SCRIPT), "--port", str(port), "--out", str(out), "--seconds", "3"])
            try:
                time.sleep(0.6)
                tx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                tx.sendto(json.dumps({"n": "1", "node_id": "NODE_1_SENSOR", "ir": 512, "rssi": -61}).encode(), ("127.0.0.1", port))
                tx.sendto(b"not json", ("127.0.0.1", port))
                tx.sendto(json.dumps({"no": "id"}).encode(), ("127.0.0.1", port))
                tx.sendto(json.dumps({"n": "3", "node_id": "NODE_3_SENTINEL", "mode": "sweep"}).encode(), ("127.0.0.1", port))
                tx.close()
                deadline = time.time() + 2
                data = {}
                while time.time() < deadline:
                    if out.exists():
                        data = json.loads(out.read_text())
                        if len(data.get("nodes", {})) == 2:
                            break
                    time.sleep(0.1)
                self.assertEqual(sorted(data["nodes"]), ["NODE_1_SENSOR", "NODE_3_SENTINEL"])
                self.assertEqual(data["nodes"]["NODE_1_SENSOR"]["data"]["ir"], 512)
                self.assertIn("lastSeen", data["nodes"]["NODE_1_SENSOR"])
            finally:
                p.wait(timeout=5)
            self.assertEqual(p.returncode, 0)


if __name__ == "__main__":
    unittest.main()
