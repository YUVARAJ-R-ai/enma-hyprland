.pragma library
// Lock, sleep and the rest, for every place that offers them.
var ITEMS = [["lock", "Lock"], ["sleep", "Sleep"], ["logout", "Log out"], ["reboot", "Restart"], ["poweroff", "Shut down"]];
var ASK_FIRST = ["reboot", "poweroff", "logout"];   // these want a second press
var COMMANDS = { lock: ["loginctl", "lock-session"], sleep: ["systemctl", "suspend"], logout: ["hyprctl", "dispatch", "exit"],
                 reboot: ["systemctl", "reboot"], poweroff: ["systemctl", "poweroff"] };
