#!/usr/bin/env python3
"""Listen for the owner's ESP/IoT nodes (spec 5.9; protocol from the kinesis project): each node
broadcasts one JSON object per UDP packet on port 4210 with "node_id" (or "n"). Writes the last
packet per node to --out. Runs only while the telemetry panel is open (the cockpit stops it)."""

import argparse
import json
import os
import pathlib
import socket
import time


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=4210)
    ap.add_argument("--out", required=True)
    ap.add_argument("--seconds", type=float, default=0, help="stop after this long (0 = until killed)")
    a = ap.parse_args()
    out = pathlib.Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    if hasattr(socket, "SO_REUSEPORT"):
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEPORT, 1)   # share the port with the kinesis gateway
    s.bind(("0.0.0.0", a.port))
    s.settimeout(0.5)
    nodes, end = {}, (time.time() + a.seconds) if a.seconds else None
    with s:
        listen(s, out, nodes, end)


def listen(s, out, nodes, end):
    while end is None or time.time() < end:
        try:
            raw, addr = s.recvfrom(2048)
        except socket.timeout:
            continue
        try:
            msg = json.loads(raw.decode("utf-8", "replace"))
        except ValueError:
            continue
        node = isinstance(msg, dict) and (msg.get("node_id") or (f"NODE_{msg['n']}" if "n" in msg else None))
        if not node:
            continue
        nodes[str(node)] = {"lastSeen": int(time.time() * 1000), "addr": addr[0], "data": msg}
        tmp = out.with_suffix(".tmp")
        tmp.write_text(json.dumps({"nodes": nodes}))
        os.replace(tmp, out)


if __name__ == "__main__":
    main()
