.pragma library
// How far each app follows the world. Honest on purpose: nothing should look accidentally unfinished.
var LEVELS = {
    live: { label: "Live", note: "open windows change too" },
    start: { label: "Next start", note: "changes when you open it again" },
    yours: { label: "Ask first", note: "your own settings: one command turns it on, and off again" },
    frame: { label: "Frame only", note: "the app allows no outside colours" }
};
var LIST = [
    { name: "Terminal (kitty)", note: "Colours, cursor and how much of the wallpaper shows through", level: "live" },
    { name: "Files (Luciole)", note: "Colours, corners, icons and how much of the wallpaper shows through", level: "live" },
    { name: "Thunar and other GTK 3 apps", note: "Colours, corners, icons, light or dark", level: "live" },
    { name: "yazi, btop, cava, Neovim", note: "All colours", level: "live" },
    { name: "Shell prompt", note: "Colours live; the world's small mark from the next line on", level: "live" },
    { name: "Loupe, volume control and other GTK 4 apps", note: "Colours and corners", level: "start" },
    { name: "Ark, qBittorrent, OBS and other Qt apps", note: "Colours and icons", level: "start" },
    { name: "Walker", note: "Colours", level: "start" },
    { name: "VS Code, Cursor, Antigravity", note: "os-rise-theme link vscode <settings folder>", level: "yours" },
    { name: "Obsidian", note: "os-rise-theme link obsidian <vault folder>", level: "yours" },
    { name: "mpv", note: "os-rise-theme link mpv ~/.config/mpv", level: "yours" },
    { name: "Chrome, Spotify, Orca", note: "Window frame, and light or dark if the app listens", level: "frame" },
    { name: "Discord, Steam, GIMP, KiCad, LibreOffice", note: "Window frame and opening motion", level: "frame" }
];
