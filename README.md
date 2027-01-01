# Enma

A complete animated desktop for Hyprland, made with [Quickshell](https://quickshell.org), for NixOS. Named after the king of hell, who decides who gets in.

![Enma](docs/media/home.webp)

## What it does

**A living dock.** At rest it is a small strip with the time and the one thing that matters now. It opens into pages:
- **Home:** clock, calendar, music, a Pomodoro timer and today's task.
- **Music and video:** what is playing, with controls and search.
- **Desktops:** all your workspaces; drag a window from one to another.
- **Computer:** disk, memory and battery.
- **Helper:** a small AI model that runs on your own computer, for when there is no internet.

**One theme for everything.** Pick a world, and the wallpaper, windows, dock, terminal, icons and apps change together, each with its own transition.

![Choosing a world](docs/media/settings.webp)

**A lock screen that scares.** Living designs that react to your typing, and worse when the password is wrong.

![A wrong password](docs/media/scare.webp)

**Room for AI agents.** They ask on your screen before they act, and one key stops them all.

**And more:** notifications, quick settings, a settings window with search, a projector helper, a disk cleaner, window animations, and a link to your phone.

## Its parts

Each part has a repo of its own, and most work without Enma:

| Repo | What it is |
|---|---|
| [hyprland-horror-lockscreen](https://github.com/YUVARAJ-R-ai/hyprland-horror-lockscreen) | the lock screen |
| [hyprland-animated-dock](https://github.com/YUVARAJ-R-ai/hyprland-animated-dock) | the animated dock shapes, moving wallpapers and the theme engine |
| [hyprland-computer-use](https://github.com/YUVARAJ-R-ai/hyprland-computer-use) | lets an AI agent use the desktop, with your permission |
| [headless-hyprland](https://github.com/YUVARAJ-R-ai/headless-hyprland) | a desktop nobody sees, for tests and pictures |
| [elan-04f3-0903-linux-driver](https://github.com/YUVARAJ-R-ai/elan-04f3-0903-linux-driver) | a driver for a fingerprint sensor |

## Sound that follows your earphones

Plug in or connect earphones and the sound moves there, with what is playing. Pull them out and it goes back. You can also choose by hand in the dock, in Quick settings and in Settings.

## Keys

| Key | Opens |
|---|---|
| Super+I | the dock |
| Super+D | apps and search |
| Super+Tab | the desktops page |
| Super+A | quick settings |
| Super+N | notifications |
| Super+M | music |
| Super+Shift+M | settings |
| Super+Shift+W | the next world |
| Super+Ctrl+W | the next wallpaper |
| Super+Alt+L | the lock screen |
| Super+Escape | stops AI agents (twice: kills them) |

Each can be changed with `programs.osRise.keys`.

## Can I install it?

You can try, but it is made for **one computer** so far: NixOS 25.11, Hyprland 0.52.1, AMD graphics, 1920x1200. If you only want the lock screen or the dock, take those repos instead; they are made to work alone.

In your flake:

```nix
inputs.enma = {
  url = "github:YUVARAJ-R-ai/enma-hyprland/stable";
  inputs.nixpkgs.follows = "nixpkgs";
  inputs.home-manager.follows = "home-manager";
};
```

In home-manager:

```nix
imports = [ inputs.enma.homeManagerModules.default ];
programs.osRise.enable = true;
```

In code and settings it is called `os-rise`, its first name. Your own settings are in `~/.config/os-rise/settings.json`. Use the branch `stable`: it moves only when every test has passed.

To undo it, set `enable = false`, or choose the previous entry in the boot menu.

## Look at it without installing

```bash
git clone https://github.com/YUVARAJ-R-ai/enma-hyprland && cd enma-hyprland
tools/os-rise-shot wait:2 ipc:"shape toggle" wait:2 shot:/tmp/enma.png
```

That starts it on a hidden desktop and takes a picture. It needs Nix.

## For building

- `shell/core` has the shared parts, `shell/services` reads data and draws nothing, and `shell/modules` has one folder for each thing you see. Modules never use each other directly, so one that fails doesn't take the rest down.
- `tools/test-all` runs every test.
- `tools/update` takes new versions of the parts from GitHub, tests everything and publishes.
- [docs/repos.md](docs/repos.md) explains how the repos work together, [docs/testing.md](docs/testing.md) how to test.

## Pictures and names

Only the world **ink** comes with pictures, which were made for it. Worlds named after films, series and games are fan work: just colours, shapes and movement. They aren't connected to or approved by the owners of those names. The backgrounds in the preview above were drawn for this page.

## Licence

[MIT](LICENSE): use it, change it and build on it. Keep the copyright notice. The fingerprint driver in `nix/fingerprint` is a change to libfprint and stays under its licence, LGPL 2.1 or later.
