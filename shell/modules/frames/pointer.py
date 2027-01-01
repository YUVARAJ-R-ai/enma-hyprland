"""Prints the pointer's place 30 times a second, and the window list three times a second, as JSON lines.
Frames.qml runs this only while a window is being dragged. One process with plain sockets: Hyprland closes
the connection after every answer, which Quickshell's own Socket reports as a warning each time."""
import os
import socket
import sys
import time

PATH = f"{os.environ['XDG_RUNTIME_DIR']}/hypr/{os.environ['HYPRLAND_INSTANCE_SIGNATURE']}/.socket.sock"


def ask(what):
    with socket.socket(socket.AF_UNIX) as s:
        s.settimeout(1)
        s.connect(PATH)
        s.sendall(what.encode())
        out = b""
        while part := s.recv(65536):
            out += part
    return " ".join(out.decode(errors="replace").split("\n"))


last = None
for i in range(30 * 120):   # two minutes at most, should the end of a drag ever be missed
    for what in ("j/clients", "j/cursorpos") if i % 10 == 0 else ("j/cursorpos",):
        line = ask(what)
        if line != last or what == "j/clients":
            print(line, flush=True)
        last = line
    time.sleep(1 / 30)
sys.exit(0)
