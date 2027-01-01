import json
import pathlib
import sys
import tempfile
import textwrap
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
from os_rise_check import rules  # noqa: E402

REPO = pathlib.Path(__file__).resolve().parents[2]

GOOD_MANIFEST = {
    "id": "a",
    "kind": "surface",
    "variants": {"main": "Main.qml"},
    "default": "main",
    "preload": True,
    "options": {"flag": {"type": "bool", "default": False}},
}


class Tree:
    """Temp repo tree: write(path, text) then check()."""

    def __init__(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = pathlib.Path(self._tmp.name)

    def write(self, rel, text=""):
        p = self.root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(textwrap.dedent(text))
        return p

    def module(self, mid, main="Item {}\n", manifest=None):
        m = dict(GOOD_MANIFEST, id=mid) if manifest is None else manifest
        self.write(f"shell/modules/{mid}/module.json", json.dumps(m))
        self.write(f"shell/modules/{mid}/Main.qml", main)
        ids = sorted(p.name for p in (self.root / "shell/modules").iterdir() if p.is_dir())
        self.write("shell/modules.json", json.dumps(ids))

    def rules(self):
        return sorted({v.rule for v in rules.check(self.root)})

    def close(self):
        self._tmp.cleanup()


class RuleTests(unittest.TestCase):
    def setUp(self):
        self.t = Tree()

    def tearDown(self):
        self.t.close()

    def test_clean_tree(self):
        self.t.module("a")
        self.assertEqual(self.t.rules(), [])

    def test_r1_module_imports_module(self):
        self.t.module("b")
        self.t.module("a", main='import "../b"\nItem {}\n')
        self.assertEqual(self.t.rules(), ["R1"])

    def test_r1_module_type_named_like_core(self):
        self.t.write("shell/core/qmldir", "module Core\nLabel 1.0 ui/Label.qml\n")
        self.t.module("a")
        self.assertEqual(self.t.rules(), [])
        self.t.write("shell/modules/a/Label.qml", "Item {}\n")
        self.assertEqual(self.t.rules(), ["R1"])

    def test_r1_module_may_import_services_and_core(self):
        self.t.write("shell/services/s/S.qml", "Item {}\n")
        self.t.module("a", main='import qs.services.s\nimport qs.core\nimport "../../core/js/x.js" as X\nItem {}\n')
        self.assertEqual(self.t.rules(), [])

    def test_r1_module_relative_core_import(self):
        # Modules load from file:// URLs; a relative import gives them private copies of core singletons.
        self.t.module("a", main='import "../../core"\nItem {}\n')
        self.assertEqual(self.t.rules(), ["R1"])

    def test_r1_module_relative_service_import(self):
        self.t.write("shell/services/s/S.qml", "Item {}\n")
        self.t.module("a", main='import "../../services/s"\nItem {}\n')
        self.assertEqual(self.t.rules(), ["R1"])

    def test_r1_service_imports_module(self):
        self.t.module("a")
        self.t.write("shell/services/s/S.qml", 'import "../../modules/a"\nItem {}\n')
        self.assertEqual(self.t.rules(), ["R1"])

    def test_r1_core_imports_service(self):
        self.t.write("shell/services/s/S.qml", "Item {}\n")
        self.t.write("shell/core/X.qml", 'import "../services/s"\nItem {}\n')
        self.assertEqual(self.t.rules(), ["R1"])

    def test_r2_missing_manifest(self):
        self.t.write("shell/modules/a/Main.qml", "Item {}\n")
        self.t.write("shell/modules.json", '["a"]')
        self.assertEqual(self.t.rules(), ["R2"])

    def test_r2_variant_file_absent(self):
        self.t.module("a", manifest=dict(GOOD_MANIFEST, variants={"main": "Main.qml", "x": "X.qml"}))
        self.assertEqual(self.t.rules(), ["R2"])

    def test_r2_default_not_variant(self):
        self.t.module("a", manifest=dict(GOOD_MANIFEST, default="nope"))
        self.assertEqual(self.t.rules(), ["R2"])

    def test_r2_option_without_default(self):
        self.t.module("a", manifest=dict(GOOD_MANIFEST, options={"x": {"type": "bool"}}))
        self.assertEqual(self.t.rules(), ["R2"])

    def test_r2_option_without_type(self):
        self.t.module("a", manifest=dict(GOOD_MANIFEST, options={"x": {"default": 1}}))
        self.assertEqual(self.t.rules(), ["R2"])

    def test_r2_enum_without_choices(self):
        self.t.module("a", manifest=dict(GOOD_MANIFEST, options={"x": {"type": "enum", "default": "a"}}))
        self.assertEqual(self.t.rules(), ["R2"])

    def test_r2_id_mismatch(self):
        self.t.module("a", manifest=dict(GOOD_MANIFEST, id="zzz"))
        self.assertEqual(self.t.rules(), ["R2"])

    def test_r2_modules_json_out_of_sync(self):
        self.t.module("a")
        self.t.write("shell/modules.json", '["a", "ghost"]')
        self.assertEqual(self.t.rules(), ["R2"])

    def test_r3_shell_direct_module(self):
        self.t.module("a")
        self.t.write("shell/shell.qml", "ShellRoot {\n  Banners {}\n}\n")
        self.assertEqual(self.t.rules(), ["R3"])

    def test_r3_shell_imports_module(self):
        self.t.module("a")
        self.t.write("shell/shell.qml", 'import "./modules/a"\nShellRoot {}\n')
        self.assertEqual(self.t.rules(), ["R3"])

    def test_r3_shell_host_only_ok(self):
        self.t.write(
            "shell/shell.qml",
            "ShellRoot {\n  CoreIpc {}\n  Variants { model: 1; ModuleHost { moduleId: modelData } }\n}\n",
        )
        self.assertEqual(self.t.rules(), [])

    def test_r4_infinite_animation(self):
        self.t.module("a", main="Item { NumberAnimation on opacity { loops: Animation.Infinite } }\n")
        self.assertEqual(self.t.rules(), ["R4"])

    def test_r4_repeating_timer_multiline(self):
        self.t.module("a", main="Item {\n  Timer {\n    interval: 1000\n    repeat: true\n  }\n}\n")
        self.assertEqual(self.t.rules(), ["R4"])

    def test_r4_one_shot_timer_ok(self):
        self.t.module("a", main="Item {\n  Timer {\n    repeat: false\n  }\n  Item { property bool repeat: true }\n}\n")
        self.assertEqual(self.t.rules(), [])

    def test_r4_timer_exception(self):
        self.t.module(
            "a",
            main="Item {\n  // rule-exception: R4 battery poll, stops on screen off\n  Timer {\n    repeat: true\n  }\n}\n",
        )
        self.assertEqual(self.t.rules(), [])

    def test_r4_nix_loop(self):
        self.t.write("nix/anim.nix", '{ animation = [ "borderangle, 1, 30, liner, loop" ]; }\n')
        self.assertEqual(self.t.rules(), ["R4"])

    def test_r4_nix_diffs_ignored(self):
        self.t.write("nix/diffs/02.patch", '-        "borderangle, 1, 30, liner, loop"\n')
        self.assertEqual(self.t.rules(), [])

    def test_r5_fixed_colour_in_module(self):
        self.t.module("a", main='Item { property color c: "#c8321f" }\n')
        self.assertEqual(self.t.rules(), ["R5"])

    def test_r5_any_hex_in_module(self):
        self.t.module("a", main='Rectangle { color: "#112233" }\n')
        self.assertEqual(self.t.rules(), ["R5"])

    def test_r5_theme_may_hold_colours(self):
        self.t.write("shell/core/Theme.qml", 'QtObject { readonly property color you: "#c8321f" }\n')
        self.assertEqual(self.t.rules(), [])

    def test_r5_fixed_colour_in_other_core(self):
        self.t.write("shell/core/Log.qml", 'QtObject { property color c: "#4CC3FF" }\n')
        self.assertEqual(self.t.rules(), ["R5"])

    def test_r6_behavior_on_width(self):
        self.t.module("a", main="Item { Behavior on width { NumberAnimation {} } }\n")
        self.assertEqual(self.t.rules(), ["R6"])

    def test_r6_property_height(self):
        self.t.module("a", main='Item { NumberAnimation { property: "height" } }\n')
        self.assertEqual(self.t.rules(), ["R6"])

    def test_r6_properties_list(self):
        self.t.module("a", main='Item { NumberAnimation { properties: "x,width" } }\n')
        self.assertEqual(self.t.rules(), ["R6"])

    def test_r6_anchor_animation(self):
        self.t.module("a", main="Item { AnchorAnimation {} }\n")
        self.assertEqual(self.t.rules(), ["R6"])

    def test_r6_opacity_ok(self):
        self.t.module("a", main="Item { Behavior on opacity { NumberAnimation {} } }\n")
        self.assertEqual(self.t.rules(), [])

    def test_r7_literal_duration(self):
        self.t.module("a", main="Item { NumberAnimation { duration: 300 } }\n")
        self.assertEqual(self.t.rules(), ["R7"])

    def test_r7_token_duration_ok(self):
        self.t.module("a", main="Item { NumberAnimation { duration: Theme.motion.snap } }\n")
        self.assertEqual(self.t.rules(), [])

    def test_r7_theme_token_out_of_range(self):
        self.t.write(
            "shell/core/Theme.qml",
            "QtObject {\n  readonly property var motion: ({ snap: 250, stamp: 700 })\n}\n",
        )
        self.assertEqual(self.t.rules(), ["R7"])

    def test_r7_theme_tokens_in_range(self):
        self.t.write(
            "shell/core/Theme.qml",
            "QtObject {\n  readonly property var motion: ({ fade: 150, stamp: 600 })\n}\n",
        )
        self.assertEqual(self.t.rules(), [])

    def test_r8_dev_input(self):
        self.t.write("shell/services/s/S.qml", 'Item { property string p: "/dev/input/event3" }\n')
        self.assertEqual(self.t.rules(), ["R8"])

    def test_r8_libinput_in_tools(self):
        self.t.write("tools/spy.py", "import libinput\n")
        self.assertEqual(self.t.rules(), ["R8"])

    def test_r8_evdev_in_tests(self):
        self.t.write("shell/tests/tst_x.qml", "// uses evdev\nItem {}\n")
        self.assertEqual(self.t.rules(), ["R8"])

    def test_shell_tests_exempt_from_style_rules(self):
        self.t.write("shell/tests/tst_x.qml", 'Item { NumberAnimation { duration: 300 } color: "#112233" }\n')
        self.assertEqual(self.t.rules(), [])

    def test_violation_fields(self):
        self.t.module("a", main="Item {\n  NumberAnimation { duration: 300 }\n}\n")
        (v,) = rules.check(self.t.root)
        self.assertEqual((v.rule, v.path, v.line), ("R7", "shell/modules/a/Main.qml", 2))

    # Holes found by the final review: each pattern below slipped past the checker.
    def test_r1_dotted_qs_import(self):
        self.t.module("b")
        self.t.module("a", main="import qs.modules.b\nItem {}\n")
        self.assertEqual(self.t.rules(), ["R1"])

    def test_r1_dotted_own_module_and_service_ok(self):
        self.t.module("a", main="import qs.modules.a\nimport qs.services.hypr\nItem {}\n")
        self.assertEqual(self.t.rules(), [])

    def test_r1_dotted_core_imports_service(self):
        self.t.write("shell/core/X.qml", "import qs.services.hypr\nItem {}\n")
        self.assertEqual(self.t.rules(), ["R1"])

    def test_r1_loader_source_other_module(self):
        self.t.module("b")
        self.t.module("a", main='Item { Loader { source: "../b/Main.qml" } }\n')
        self.assertEqual(self.t.rules(), ["R1"])

    def test_r3_create_component_in_shell(self):
        self.t.module("a")
        self.t.write("shell/shell.qml", 'ShellRoot {\n  Component.onCompleted: Qt.createComponent("modules/a/Main.qml")\n}\n')
        self.assertEqual(self.t.rules(), ["R3"])

    def test_r3_brace_on_next_line(self):
        self.t.module("a")
        self.t.write("shell/shell.qml", "ShellRoot {\n  Banners\n  {}\n}\n")
        self.assertEqual(self.t.rules(), ["R3"])

    def test_r6_animation_on_width(self):
        self.t.module("a", main="Item { NumberAnimation on width { to: 5 } }\n")
        self.assertEqual(self.t.rules(), ["R6"])

    def test_r6_behavior_on_anchors(self):
        self.t.module("a", main="Item { Behavior on anchors.leftMargin { NumberAnimation {} } }\n")
        self.assertEqual(self.t.rules(), ["R6"])

    def test_r4_frame_animation(self):
        self.t.module("a", main="Item { FrameAnimation { running: true } }\n")
        self.assertEqual(self.t.rules(), ["R4"])

    def test_r4_nested_one_line_timer(self):
        self.t.module("a", main="Item { Timer { repeat: true } }\n")
        self.assertEqual(self.t.rules(), ["R4"])

    def test_r4_negative_loops(self):
        self.t.module("a", main="Item { NumberAnimation on opacity { loops: -2 } }\n")
        self.assertEqual(self.t.rules(), ["R4"])

    def test_r4_restart_on_finished(self):
        self.t.module("a", main="Item { NumberAnimation { id: a; onFinished: a.restart() } }\n")
        self.assertEqual(self.t.rules(), ["R4"])

    @unittest.skipUnless((REPO / "shell").is_dir(), "shell/ not created yet")
    def test_real_tree_clean(self):
        self.assertEqual(rules.check(REPO), [])


class Worlds(unittest.TestCase):
    def good(self):
        import json
        import pathlib
        return json.loads((pathlib.Path(__file__).parents[2] / "shell/worlds/ink/world.json").read_text())

    def test_meaning_contrast_and_names(self):
        from os_rise_check.worlds import check_world
        self.assertEqual(check_world(self.good()), [])
        for path, value, reason in (("you", "#3060ff", "warm"), ("agent", "#ff8000", "cool"), ("paper", "#333333", "hard to read"), ("line", "red", "rrggbb")):
            w = self.good()
            w["colors"][path] = value
            self.assertIn(reason, " ".join(check_world(w)))
        w = self.good()
        w["pictures"][0]["image"] = "../../etc/passwd"
        self.assertIn("unsafe", " ".join(check_world(w)))
        self.assertTrue(check_world([]))


if __name__ == "__main__":
    unittest.main()
