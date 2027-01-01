# Testing OS Rise

## Automatic (safe, run any time)

```bash
tools/test-all      # rules, Python tests, QML logic tests, qml-lint, every isolated qs test
nix flake check     # the same rules and tests, the home-manager module evaluates, the 5 MB limit
```

None of these touch your desktop:
- The `qs` tests run with no display, no Hyprland socket, no D-Bus, and temporary HOME and state folders.
- Every command the cockpit would run is captured, never executed.
- The Gate's password test uses a test-only `pam_permit` service, never your account.

## By hand, full screen at real speed (you run it)

A Hyprland window inside Hyprland barely redraws (it freezes even with no OS Rise code in it), so test from a text console:
1. Ctrl+Alt+F3, log in, `cd /mnt/drive1/projects/My_os_rise && tools/os-rise-nested`.
2. Keys use Alt, as below. Alt+Shift+E quits; then type `exit`.
3. Ctrl+Alt+F2 returns to your desktop, which keeps running the whole time.

## By hand, in a nested window (you run it)

```bash
tools/os-rise-nested                 # everything
tools/os-rise-nested --only gate     # one module by itself, to isolate a bug
tools/os-rise-nested --safe          # safe mode: core and the menu only
tools/os-rise-nested --dry-run       # print what it would do and run nothing
```

It opens Hyprland **as a window** with the cockpit from this repo, using a temporary copy of `shell/` and temporary settings. Your real session owns the Super key, so **inside the window every key uses Alt**:

| Nested window | Real session (after patch 12) | Opens |
|---|---|---|
| Alt+Shift+M | Super+Shift+M | Customization menu |
| Alt+D | Super+D | Command line |
| Alt+A | Super+A | Quick settings |
| Alt+N | Super+N | Notification centre |
| Alt+C | Super+C | Crew |
| Alt+U | Super+U | Hunter |
| Alt+B | Super+B | Storehouse |
| Alt+R | Super+R | Telemetry |
| Alt+, | Super+, | Phone |
| Alt+W | Super+Tab | Desktops page of the dock |
| Alt+Esc (twice = kill) | Super+Esc | Abort agents |
| Alt+Shift+L | Super+Alt+L | Lock (the Gate) |
| Alt+\` / Alt+Shift+\` | Super+\` / Super+Shift+\` | Allow / deny an agent's request |
| Alt+Shift+W | Super+Shift+W | Next world |
| Alt+Ctrl+W | Super+Ctrl+W | Next wallpaper in this world |
| Alt+I | Super+I | Living shape |
| Alt+M | Super+M | Music session |
| no key | Super+Alt+Space | Pomodoro: start or pause. Super+Alt with full stop: next part, = or -: five minutes more or less |
| no key | Super+Alt+G | Google Lens: choose a part of the screen |
| hold Alt | hold Super | Cockpit; let go to close |
| Alt+drag / Alt+right-drag | Super+drag / Super+right-drag | Move (the landing place lights up) / resize |
| Alt+Shift+F, Alt+F | Super+Shift+F, Super+F (already yours) | Float, full screen |
| Alt+Shift+arrows | Super+Shift+arrows (with `rollBinds`) | Window roll |
| Alt+1…6, Alt+Return, Alt+Q, Alt+Shift+E | — | workspaces, kitty, close, quit |

**Before you start:** the Gate locks the *nested* Hyprland only.
- Its default PAM service is `login`, so your normal password works.
- If anything goes wrong inside the lock, close the nested window (Alt+Shift+E won't work while locked). Your real session is unaffected.

### Checklist

- [ ] **Seal Stamp** on a workspace switch.
- [ ] **Windows:** switch worlds with a few terminals open. Border, corners, shadow and opening motion follow the world. Menu → Window motion picks Snap, Glide or Weight for all worlds.
- [ ] **Frames:** each new window gets one short flourish in the gap around it. Dialogs under 200 px and more than three windows at once stay quiet.
- [ ] **Drag:** Alt+drag a tiled window: the place it will land lights up, and it lands there. This must look smooth; if it doesn't, switch it off in Menu → Window frames.
- [ ] **Notifications** (only after the cockpit is your real desktop: in the nested window, your session's swaync still owns notifications, so `notify-send` lands there):
  - `notify-send Test hello` arrives as a parchment raven (top right).
  - `notify-send -a claude "Needs your input"` opens the blue System window.
  - With kitty focused, an app message waits, then lands as one scroll when you switch workspace.
  - Right-click dismisses with a spark.
- [ ] **Centre (Alt+N):**
  - Ledger groups people / crew / realm (muted, counted), with a summary line.
  - Flight Log lists today. Type a line at the bottom and press Enter.
- [ ] **Quick settings (Alt+A):**
  - Lecture / Forge / Leisure / Night watch apply in one press.
  - Wi-Fi list shows at once and refreshes. A new locked network asks for its password; a wrong one says so.
  - Bluetooth, outputs, volume and brightness sliders work.
  - Restart asks twice.
- [ ] **Volume / brightness:** a red brush stroke paints to the level and fades.
- [ ] **Command line (Alt+D):**
  - Type an app name.
  - `24-hour` opens the menu.
  - `/notes` finds files.
  - `> tok` searches the clipboard.
  - `shot` screenshots a region.
  - `claude say hi` opens a new Orca agent.
- [ ] **Crew (Alt+C):** your Orca agents by project. Click one to focus it in Orca.
- [ ] **Abort (Alt+Esc):** the red 止 flash. Agents get Ctrl-C. A second press within 2 s closes them.
- [ ] **Hunter (Alt+U):** see `docs/hunter.md`. Not connected: it says how, and **Connect** opens a terminal.
  - Connected: level, rank, XP, streak, today's quests. **Done** turns into "Waiting for your OK in the app".
  - Offline: the old data with its time; what you add is kept and sent later.
- [ ] **Storehouse (Alt+B):**
  - Gauges.
  - "What's eating space?" lists caches, old build folders, Docker and the trash.
  - **Free** shows the size first and acts on the second press.
  - Nix GC opens a terminal.
  - Memory tab lists apps grouped, with Orca as one.
- [ ] **Telemetry (Alt+R):** CPU, RAM, battery health and draw, temperature, network, containers, and IoT nodes if one is broadcasting.
- [ ] **Desktops (Alt+W):** the dock opens on its Desktops page. Click a desktop to go there; drag a window onto another one. + adds an app to the row. Settings → Windows → Overview → **table** or **flat** for the older views.
- [ ] **Dock pages (Tab moves between them):** Home, Music and video, Desktops, Computer. `yt words` + Enter lists YouTube results inside the dock.
- [ ] **Settings:** every page shows its settings directly; a changed part shows **Reset**.
- [ ] **The Gate (Alt+Shift+L):**
  - Ink mountains in 3D, embers rising, the kanji of the day, time, Hunter line.
  - The password unlocks. A wrong one shakes the field.
- [ ] **Night watch:** `qs -p <cfg> ipc call nightwatch preview true`: frost at the edges, warmer and dimmer, one dry comment. `false` clears it.
- [ ] **Wallpaper:** set Menu → Wallpaper → Image. Switching workspaces slides the picture with depth.
- [ ] **Roll:** Alt+Shift+arrows move a window with a Swing roll. Try Card Flip, Tumble and Barrel in the menu.
  - Pass criteria (spec 6.3): no flash or double image, under 600 ms, no stutter.
  - If it passes, set `programs.osRise.rollBinds = true`.
- [ ] **Presets:** Menu → Presets → Shinobi / System / Realm / Minimal change the whole look. "Save as…" keeps your own.
- [ ] **Agents:**
  - `tools/agent-screen start` opens a cage window.
  - Register `tools/cockpit-mcp` (docs/agents.md).
  - Ask an agent to take a screenshot: the bar's edge glows blue.
  - Ask it to type on your desktop: the prompt asks first.
- [ ] **Phone (Alt+,):** after patch 08 and pairing: reach, ring, send clipboard, phone screen. Phone messages arrive as ravens with a reply field.
- [ ] **Debug commands:**
  - `qs -p <cfg> ipc call core modules` lists every module as `ready`.
  - `disable stamp` / `enable stamp`.
  - `safe true` leaves only the menu.
- [ ] **Broken settings:** write `{oops` into the printed settings file.
  - The cockpit keeps running and the menu header turns amber.
  - Menu changes are refused rather than wiping the file.
- [ ] **Idle cost:** leave it for a minute and watch `btop`. Expect `qs` at about 1% CPU and under about 400 MB (spec §10 targets).

## If the Gate ever crashes while locked (real session)

Hyprland keeps the screen locked, on purpose: it never unlocks by itself. The module sets `misc:allow_session_lock_restore`, so another locker can take over:

1. Press Ctrl+Alt+F3 and log in on the text console.
2. Run `hyprctl --instance 0 dispatch exec hyprlock`. hyprlock stays installed for exactly this.
3. Press Ctrl+Alt+F1 (or F2) to go back, and unlock with your password in hyprlock.
4. Restart the cockpit: `hyprctl dispatch exec "qs -c os-rise"`, or log out and back in.

## How fast apps open

```bash
tools/measure-apps                                               # kitty, yazi, Thunar; under a minute
tools/measure-apps "Chrome=google-chrome-stable --no-first-run"  # any other app
```

It runs in a hidden copy with empty profiles; your desktop is not touched. On 2026-12-24, with the laptop busy (first / second open, seconds):
kitty 0.52 / 0.48, yazi 0.35 / 0.44, Thunar 0.72 / 0.42, Thunar kept ready 0.23 / 0.18, Chrome 5.95 / 1.16.

## Battery (you run it, on battery)

```bash
tools/measure-battery --seconds 300    # average draw over 5 minutes; reads /sys only
```

Run it before and after each Phase 0 patch (`nix/diffs/README.md`), with the same apps open each time.

## Projector and sound (29 Dec 2026)

Rehearse a projector in a hidden copy, never on the owner's screen:

    tools/os-rise-shot wait:3 "hypr:output create headless HDMI-A-9" wait:2.5 keys:"-k 3" wait:3 "exec:grim -o HDMI-A-9 /tmp/p.png" …

- Keys 1 to 4 pick duplicate, extend, projector only, laptop only. "Projector only" and size changes go back after 15 seconds without "Keep it".
- `hypr:output remove HDMI-A-9` must light the first screen again, with the dock on it (`ModuleHost` makes windows again when their screen is gone).
- With two screens the pretend mouse counts both as one surface: halve x.
- Sound devices need a pretend PipeWire (null sinks, `wireplumber -p policy`); the hidden copy cannot see the real one on purpose. `tests/qs/screens` and `tst_screens.qml` cover the rest.
- Never tried here: a real projector, a real microphone, switching a real sound card's profile.

## The helper (29 Dec 2026)

A small model on this computer, page "Helper" in the dock (Super+Alt+A). It only writes text; nothing it says is run.

- Model: `~/models/copilot/Qwen3.5-4B-Q4_K_M.gguf` (`programs.osRise.helper.model`). Not in the repo and not downloaded by the build. Engine: `nix/helper-engine.nix`, because llama.cpp 10240 answers with an error on these models.
- Chosen by running its commands in a sandbox on made-up files, with instructions and questions it had not seen: Qwen 4B 9 of 12, Gemma 4 E4B 6 or 7, Bonsai 2 9B 6. Questions that resemble the examples in the instructions gave everyone 10 of 12, so never judge a model by those. Errors and git: 6 of 6. Earlier coding test: 3 of 6. Scripts: `~/models/copilot/tests`.
- Uses 4.5 to 5 GB while awake (`--cache-ram 512`: without a limit the engine keeps about 160 MB of every new question, up to 8 GB), about 10 words a second, first answer after about 15 seconds. It leaves memory after 5 idle minutes.
- To test the page without a model, point `OS_RISE_LLAMA` at a script that listens on the socket given by `--host` and streams an answer.

### In the terminal: `ask` (`tools/ask`)

- The model asks for a tool, `ask` does it and gives back the result, at most 6 times for one question. The cockpit owns the model (`ipc call helper wake`), so the dock and the terminal share one copy.
- Alone it may only look: list, search, read, git, inside the folder it was started in, never files named like keys or passwords. `run` needs a y on the terminal every time.
- A "no" ends the question. When it went on, the real model said "no program uses port 3000" although nothing had run.
- Text through a pipe is answered without tools. The engine ignores `tool_choice: "none"`: leave `tools` out instead.
- To try it on an engine of your own: `OS_RISE_QS_ARGS` = a script that prints `{"sock": "...", "trouble": ""}`.

## The fingerprint sensor (29 Dec 2026)

Elan 04f3:0903, 80x80 pixels at 500 dpi, so about 4 x 4 mm. libfprint compares minutiae and needs about 10; one touch has 1 to 9. The driver in `nix/fingerprint/elan-0903-own-matching.patch` lays the ridges of a touch over 20 saved ones (all shifts, turns up to 32 degrees) and wants an agreement of 0.66.

- Measured on 36 touches of 3 fingers: right finger 23 of 36 on the first touch (with 7 to 15 saved touches), wrong finger 0 of 180 tries, the best of those 0.59. A wrong touch gets in about 1 time in 500: an estimate from the tail of those scores, not a measurement. That is why it is for the lock screen and the startup screen only, never for `sudo`.
- Tried and dropped, no gain: bending one touch to fit the other, stitching saved touches together, subtracting a mirrored score, a picture of the empty sensor.
- `tools/finger-scan` takes new scans (private: never commit them). `tools/fingerprint/build` makes a pretend sensor that replays them through the real driver and libfprint.

## The startup screen: password or finger (2 Jan 2027)

Type the password as always, or press Enter with nothing typed (or click the fingerprint) and touch the sensor within 10 seconds. After 5 wrong fingers only the password counts, until the next start.

- SDDM checks one thing at a time and silently drops a second one. So a typed password never waits for the sensor, and one typed while the sensor waits is held and goes in right after it.
- After every change to `nix/boot` or `nix/parts/fingerprint-lock.nix`: `nix build --no-link -L .#startup-test` (about 2 minutes). Two virtual computers sign in with the real SDDM and a pretend sensor. A mistake there locks the owner out.
- A sign-in by finger doesn't open the keyring (stored app passwords), because the keyring needs the typed password. An app may ask for it once.

## Earphones in, earphones out (2 Jan 2027)

WirePlumber remembers the last choice by hand and lets it win over anything new, so new earphones got no sound. `services/audio` now chooses whatever was just plugged in or connected (USB, Bluetooth, the jack). Pulled out, WirePlumber goes back to the one before. A projector never takes the sound by itself.

- By hand: click the word beside the volume in the dock (next output), the buttons in Quick settings, or Settings, Sound and microphone. There is also the switch that turns the automatic part off.
- Right after a switch the loudness is never above 100%.
- `tools/qs-test sound` plugs pretend earphones into a private sound system. Real ones can only be tried by the owner.

## The lock screen's night look (29 Dec 2026)

Seven living designs (`shell/modules/gate/shaders/*.frag`): stare, signal, cell (these three need the owner's lock picture), eye, horizon, corridor, thing.

- Super+L locks. Tab shows the next design, Shift+Tab the one before; so do the arrows at the top, which appear when the mouse moves. The choice stays.
- Typing changes the picture. A wrong password: black for half a second, then it hits, with a sound; the second in a row hits twice, the third and later three times. You can type during all of it. Settings: "Lock, phone and keys" has the sound switch. Never more than three flashes a second.
- The right password: the design opens onto the desktop (`Entry.qml` draws it over the free desktop).
- 30 s after the last key or mouse move the picture stands still, to save the battery.
- If the design can't be drawn, the plain password form shows. The older looks are the variants `painted` and `scene`.
- After changing a `.frag`: `tools/make-shaders path/to/qsb`. Sounds: `tools/make-sounds`.
- Measured at 1920x1200 on the laptop's graphics chip: 33 to 61 % busy at 60 pictures a second, with everything else that ran at the time.
- Known in hidden copies only: when the only keyboard goes away (each `wtype`), the lock's field gets no more keys. The older look does the same. Put all keys of one lock into a single `keys:` step.

## The agent tools, for real (1 Jan 2027)

`tools/cockpit-mcp` driven by a pretend agent in hidden copies (not by Claude itself): reading, screenshot, opening kitty, typing, keys, clipboard, moving and closing windows, allow, deny, no answer, and the agents' own screen all work.

- Found and fixed: the first typed letters could get lost (8 of 10 commands right before the 150 ms wait, 10 of 10 after).
- Doesn't work: `click`. ydotool needs `ydotoold`, which nothing starts. Never test it in a hidden copy: it moves the real mouse.
- Not tested: `browser_open`.
- "Agents act on" is "own screen" by default: start one with `os-rise-agent-screen start`, or every typing and opening tool gives an error.
