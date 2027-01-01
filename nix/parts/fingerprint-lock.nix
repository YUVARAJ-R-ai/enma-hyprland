# A finger counts only on the OS Rise lock screen and the startup screen. `username`: the owner's, from their flake.
{
  config,
  lib,
  pkgs,
  username,
  ...
}: {
  # Only where a line below says so. Otherwise it would count everywhere, also for sudo and passwd.
  options.security.pam.services = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {config.fprintAuth = lib.mkDefault false;});
  };
  # The lock screen: one service for the password (it doesn't wait for a finger first), one for the finger.
  config.security.pam.services = lib.mkIf config.home-manager.users.${username}.programs.osRise.enable {
    os-rise-gate = {};
    os-rise-fp = {
      fprintAuth = true;
      unixAuth = false;
      # Listens as long as the screen is locked. The lock screen starts this 3 times, so 6 wrong touches at most.
      rules.auth.fprintd.settings = {
        max-tries = 2;
        timeout = -1;
      };
    };
    # The startup screen: a typed password is checked as always, without the sensor. Only an empty one (Enter with nothing
    # typed) asks for the finger: one touch, 10 seconds. Anything that goes wrong in the first line means "password".
    sddm = lib.mkIf config.services.displayManager.sddm.enable {
      text = lib.mkForce ''
        auth [success=ignore default=1] ${config.security.pam.package}/lib/security/pam_exec.so quiet expose_authtok ${pkgs.writeShellScript "nothing-typed" ''[ -z "$(${pkgs.coreutils}/bin/head -c 1)" ]''}
        auth [success=done default=die] ${config.services.fprintd.package}/lib/security/pam_fprintd.so max-tries=1 timeout=10
        auth      substack      login
        account   include       login
        password  substack      login
        session   include       login
      '';
    };
  };
}
