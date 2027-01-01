# NixOS: the sensor Elan 04f3:0903 works with fprintd. Which programs accept a finger is up to you (security.pam.services.<name>.fprintAuth):
# NixOS turns it on everywhere as soon as fprintd is enabled, also for sudo. A wrong finger gets in about 1 time in 500 (an estimate).
{
  services.fprintd.enable = true;
  nixpkgs.overlays = [
    (final: prev: {
      libfprint = prev.libfprint.overrideAttrs (old: {
        patches = (old.patches or []) ++ [./elan-0903-own-matching.patch];
      });
    })
  ];
}
