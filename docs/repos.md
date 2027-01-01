# The six repos

| Folder in `projects/` | On GitHub | What it is |
|---|---|---|
| `My_os_rise` | `enma-hyprland` | **Enma**, the whole desktop (in its code and settings: `os-rise`); puts the parts together |
| `hyprland-horror-lockscreen` | `hyprland-horror-lockscreen` | the lock screen |
| `hyprland-animated-dock` | `hyprland-animated-dock` | theme engine, the dock that assembles itself, moving wallpaper |
| `elan-04f3-0903-linux-driver` | `elan-04f3-0903-linux-driver` | the driver for the fingerprint sensor |
| `hyprland-computer-use` | `hyprland-computer-use` | lets an AI agent use the desktop |
| `headless-hyprland` | `headless-hyprland` | a desktop nobody sees, for tests |

All six are public. The planning notes, the patches for the owner's own computer and the agents' instructions are not: git ignores them here (see `.gitignore`), and a private repo, `enma-private-notes`, has them as of 1 January 2027.

## The way of a change

1. Work in the part's own folder (one chat for each folder), test, commit, **push to GitHub**.
2. In `My_os_rise`: `tools/update`. It takes the newest version of every part from GitHub, never from the folders here, runs every test, commits, and pushes. If a test fails, it puts the old versions back and publishes nothing.
3. Install: `cd ~/nixos-config && nix flake update os-rise && nixos-rebuild boot --flake .#nixos-y --sudo`, then restart.

Something changed in OS Rise itself: commit on `main`, then the same steps 2 and 3.

## The rules that keep the computer working

- **`main`** is where work goes. **`stable`** is what the computer installs. Only `tools/update` moves `stable`, and only after every test passed. Never push to it by hand.
- A part is changed only in its own folder. OS Rise holds a copy, and `tools/os-rise-check` refuses a copy that was edited here.
- `parts.json` says which version of each part is in use and where its files go. A file that moves in a part needs a change there.
- Nothing changes on the computer until step 3. Nothing updates by itself.
- Something is broken after a restart: choose the entry before it in the boot menu. Then, in `My_os_rise`, `git revert` the bad commit and do steps 2 and 3. A part that was the cause must be fixed in its own folder first, or the next update brings the fault back.
- Tests can't see everything: how it looks and feels, real sound, the real finger. After an install, try the thing that changed.
- Never in any repo: fingerprint scans, keys, names and mail addresses.
- The wallpapers, screenshots and films are public in `enma-hyprland`, on the branch `gallery`, so that an install doesn't download them. They are not under the MIT licence. New ones: `tools/pictures FOLDER`, look at each one, then copy them to that branch.
