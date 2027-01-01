pragma Singleton
import QtQuick
import Quickshell

// One tagged line per event: "[os-rise][<module>] <level>: <message>".
Singleton {
    function line(id, level, msg) { return "[os-rise][" + id + "] " + level + ": " + msg }
    function info(id, msg) { console.info(line(id, "info", msg)) }
    function warn(id, msg) { console.warn(line(id, "warn", msg)) }
    function error(id, msg) { console.error(line(id, "error", msg)) }
}
