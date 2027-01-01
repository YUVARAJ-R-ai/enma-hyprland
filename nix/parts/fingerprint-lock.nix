# A finger counts only on the OS Rise lock screen. `username`: the owner's, from their flake.
{
  config,
  lib,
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
  };
}
