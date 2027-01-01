# The music session listens through cava. Without it the session still works, with a still scene.
{ config, lib, pkgs, ... }: {
  config = lib.mkIf config.programs.osRise.enable { home.packages = [ pkgs.cava ]; };
}
