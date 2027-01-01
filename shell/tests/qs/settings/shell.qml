import QtQuick
import Quickshell
import Quickshell.Io
import "./core"
import "./lib"

ShellRoot {
    QsTest { id: t }
    FileView { id: raw; path: Settings.path; blockLoading: true }
    Timer {
        interval: 300; running: true
        onTriggered: {
            const g = Settings.module("good")
            t.check("tst_settings_badfile_defaults", g && g.enabled === true && g.options.flag === false, JSON.stringify(g))
            t.check("tst_settings_badfile_error", Settings.resolved.errors.length >= 1, JSON.stringify(Settings.resolved.errors))
            t.check("tst_settings_badfile_untouched", raw.text() === "{not json", raw.text())
            const saved = Settings.save({ version: 1, modules: { good: { enabled: false } } })
            t.check("tst_settings_no_save_over_broken", saved === false, "save returned " + saved)
            t.check("tst_settings_broken_error_kept", Settings.parseError !== "" && Settings.user === null, "parseError=" + Settings.parseError)
            t.check("tst_settings_path_env", Settings.path.indexOf("/config/os-rise/settings.json") !== -1, Settings.path)
            t.done()
        }
    }
}
