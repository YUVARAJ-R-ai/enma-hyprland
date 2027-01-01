pragma Singleton
import QtQuick
import Quickshell

// Where things live and which programs to call. Every path can be overridden by env for tests.
Singleton {
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/os-rise"
    readonly property string cache: (Quickshell.env("XDG_CACHE_HOME") || home + "/.cache") + "/os-rise"
    readonly property string config: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/os-rise"
    readonly property string runtime: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/os-rise"
    readonly property string python: Quickshell.env("OS_RISE_PYTHON") || "python3"
    readonly property string orca: Quickshell.env("OS_RISE_ORCA") || "orca"
    readonly property string orcaStatus: Quickshell.env("OS_RISE_ORCA_STATUS") || home + "/.config/orca/agent-hooks/last-status.json"
    readonly property string nmcli: Quickshell.env("OS_RISE_NMCLI") || "nmcli"
    readonly property string brightnessctl: Quickshell.env("OS_RISE_BRIGHTNESSCTL") || "brightnessctl"
    readonly property string cliphist: Quickshell.env("OS_RISE_CLIPHIST") || "cliphist"
    readonly property string fd: Quickshell.env("OS_RISE_FD") || "fd"
    readonly property string kdeconnect: Quickshell.env("OS_RISE_KDECONNECT") || "kdeconnect-cli"
    readonly property string chrome: Quickshell.env("OS_RISE_CHROME") || "google-chrome-stable"
    readonly property string ytdlp: Quickshell.env("OS_RISE_YTDLP") || "yt-dlp"
    readonly property string mpris: Quickshell.env("OS_RISE_MPRIS") || ""   // mpv's script that lets the dock control it
    readonly property string pwDump: Quickshell.env("OS_RISE_PWDUMP") || "pw-dump"
    readonly property string llama: Quickshell.env("OS_RISE_LLAMA") || "llama-server"
    readonly property string helperModel: Quickshell.env("OS_RISE_HELPER_MODEL") || home + "/models/copilot/helper.gguf"
    readonly property string cava: Quickshell.env("OS_RISE_CAVA") || "cava"
    readonly property string services: Quickshell.shellDir + "/services"
    // This cockpit's own qs invocation, for IPC calls it makes to itself from helpers.
    readonly property string qs: Quickshell.env("OS_RISE_QS") || "qs"
    readonly property bool inHyprland: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""
}
