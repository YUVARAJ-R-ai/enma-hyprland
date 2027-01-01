# Login-time window motion (spec 5.7): the Hyprland `animations` section for one variant,
# read from the same table the cockpit switches live (shell/modules/motion/curves.json).
variant: let
  table = builtins.fromJSON (builtins.readFile ../../shell/modules/motion/curves.json);
  v = table.${variant} or table.snap;
in {
  enabled = true;
  bezier = v.bezier;
  animation = v.animation;
}
