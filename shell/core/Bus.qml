pragma Singleton
import QtQuick
import Quickshell

// Module-to-module requests without imports (R1): "open the menu at bar", "lock now".
// A module listens for its own target; nobody depends on anybody's files.
Singleton {
    property bool locked: false   // set by the Gate: nothing asks the network behind a locked screen
    signal request(string target, string action, var arg)
    function send(target, action, arg) { request(target, action, arg === undefined ? null : arg) }
}
