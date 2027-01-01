# A way back in if the lock screen itself is stuck or gone: one key that works while locked. It restarts the
# cockpit, which sees that Hyprland is still locked and asks for the password again. It never unlocks anything.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.osRise;
  start = lib.findFirst (lib.hasInfix "os-rise-start") "" config.wayland.windowManager.hyprland.settings.exec-once;
  rescue = pkgs.writeShellScript "os-rise-lock-rescue" ''
    ${pkgs.procps}/bin/pkill -9 -u "$(${pkgs.coreutils}/bin/id -u)" -f 'bin/(qs|quickshell) -c os-rise$|^${cfg.package}/bin/\.quickshell-wrapped$'   # the second: after a crash it restarts itself without arguments
    ${pkgs.coreutils}/bin/sleep .5
    exec ${start}
  '';
in {
  config = lib.mkIf (cfg.enable && cfg.autostart) {
    wayland.windowManager.hyprland.settings.bindl = ["SUPER CTRL ALT, L, exec, ${rescue}"];
    # The idle timer's own search path has no `qs` in it, so it always fell back to the old lock screen (hyprlock).
    # Set in the command itself: NixOS adds a file of its own beside this unit, whose PATH beats an Environment line here.
    systemd.user.services.hypridle.Service.ExecStart = lib.mkIf config.services.hypridle.enable (lib.mkForce
      "${pkgs.coreutils}/bin/env PATH=${cfg.package}/bin:${pkgs.hyprlock}/bin:${pkgs.coreutils}/bin:/run/wrappers/bin:/etc/profiles/per-user/%u/bin:/run/current-system/sw/bin ${lib.getExe config.services.hypridle.package}");
  };
}
