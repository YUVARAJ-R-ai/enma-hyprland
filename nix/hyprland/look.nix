# Login-time window look for one world: the same values the cockpit applies live
# (shell/modules/motion/look.json + curves.js `look`), so windows are right before the shell is up.
lib: world: let
  base = builtins.fromJSON (builtins.readFile ../../shell/modules/motion/look.json);
  hex = lib.removePrefix "#";
  c = world.colors;
in
  lib.recursiveUpdate base {
    decoration.rounding = world.radius;
    general."col.active_border" = "rgb(${hex c.winAccent}) rgb(${hex c.accent}) 45deg";
    general."col.inactive_border" = "rgba(${hex c.winAccent}40)";
  }
