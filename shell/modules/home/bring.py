"""bring.py <window address>...: moves windows that agents opened to the desktop Orca is on, without following them.
An agent's program carries Orca's mark: terminals in Orca have ORCA_PANE_KEY in their environment, and children inherit it."""
import json
import os
import pathlib
import re
import socket
import sys


def ask(what):
    with socket.socket(socket.AF_UNIX) as s:
        s.settimeout(1)
        s.connect(f"{os.environ['XDG_RUNTIME_DIR']}/hypr/{os.environ['HYPRLAND_INSTANCE_SIGNATURE']}/.socket.sock")
        s.sendall(what.encode())
        out = b""
        while part := s.recv(65536):
            out += part
    return out.decode(errors="replace")


def by_agent(pid):
    try:
        return any(v.startswith(b"ORCA_PANE_KEY=") for v in pathlib.Path(f"/proc/{int(pid)}/environ").read_bytes().split(b"\0"))
    except (OSError, ValueError):
        return False


def moves(clients, opened, marked=by_agent):
    """-> [(address, workspace)]. A second window of a program stays where the owner has that program."""
    orca = next((c for c in clients if re.fullmatch("orca(-ide)?", c.get("class", ""), re.I)), None)
    if not orca:
        return []
    home = orca["workspace"]
    out = []
    for c in clients:
        if c["address"] not in opened or c["pid"] == orca["pid"] or c["workspace"]["id"] == home["id"]:
            continue
        if any(o["pid"] == c["pid"] and o["address"] not in opened for o in clients) or not marked(c["pid"]):
            continue
        out.append((c["address"], str(home["id"]) if home["id"] > 0 else home["name"]))
    return out


if __name__ == "__main__":
    for address, workspace in moves(json.loads(ask("j/clients")), set(sys.argv[1:])):
        ask(f"/dispatch movetoworkspacesilent {workspace},address:{address}")
