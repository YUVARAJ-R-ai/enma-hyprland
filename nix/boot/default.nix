# Boot menu (GRUB) and login (SDDM) in the look of the lock screen. A NixOS module, added by the optional patch
# nix/diffs/13-boot-look.patch; the cockpit never needs it. The owner's own picture is not in the repo or the Nix
# store: both places look for it in /var/lib/os-rise, filled by `sudo os-rise-boot-pictures <worlds folder>`.
# Without it they show the ink circle, so this evaluates and boots on any computer.
{
  config,
  lib,
  pkgs,
  ...
}: let
  gate = ../../shell/modules/gate;
  sddm = pkgs.runCommand "os-rise-sddm" {} ''
    t=$out/share/sddm/themes/os-rise
    mkdir -p $t/shaders
    cp --no-preserve=mode ${./sddm}/* ${gate}/Painting.qml $t/
    ${lib.optionalString (lib.hasInfix "pam_fprintd" (config.security.pam.services.sddm.text or "")) "echo finger=true >>$t/theme.conf"}
    cp ${gate}/shaders/smile.frag.qsb ${gate}/shaders/seal.frag.qsb $t/shaders/
  '';
  grub = pkgs.runCommand "os-rise-grub" {nativeBuildInputs = [pkgs.grub2];} ''
    mkdir $out
    cp ${./grub}/* $out/
    for size in 20 28; do
      grub-mkfont --name "OS Rise" --size $size --output $out/os-rise-$size.pf2 ${pkgs.eb-garamond}/share/fonts/opentype/EBGaramond12-Regular.otf
    done
  '';
  # Whole file or nothing: written beside the old one, then renamed.
  place = ''
    if [ -f /var/lib/os-rise/grub.png ] && [ -d /boot/theme ]; then
      ${pkgs.coreutils}/bin/cp /var/lib/os-rise/grub.png /boot/theme/background.new &&
        ${pkgs.coreutils}/bin/mv /boot/theme/background.new /boot/theme/background.png || true
    fi
  '';
  pictures = pkgs.writeShellScriptBin "os-rise-boot-pictures" ''
    set -eu
    from="''${1:?usage: sudo os-rise-boot-pictures ~/.local/share/os-rise/worlds}"
    [ -f "$from/lock/john.jpg" ] && [ -f "$from/lock/john-order.png" ] || { echo "no lock pictures in $from/lock" >&2; exit 1; }
    to="''${OS_RISE_BOOT_DIR:-/var/lib/os-rise}"
    ${pkgs.coreutils}/bin/install -d -m 755 "$to" "$to/lock"
    ${pkgs.coreutils}/bin/install -m 644 "$from/lock/john.jpg" "$from/lock/john-order.png" "$to/lock/"
    [ ! -f "$from/thrones/garamond.ttf" ] || ${pkgs.coreutils}/bin/install -m 644 "$from/thrones/garamond.ttf" "$to/lock/"
    # The same place and size as on the lock screen, on a 1920x1200 black ground.
    ${pkgs.imagemagick}/bin/magick -size 1920x1200 xc:black \( "$from/lock/john.jpg" -resize x1032 \) -geometry +221+102 -composite \
      -depth 8 -define png:color-type=2 "$to/grub.new.png"
    ${pkgs.coreutils}/bin/mv "$to/grub.new.png" "$to/grub.png"
    ${place}
    echo "Done. The login screen shows it now, the boot menu at the next start."
  '';
in {
  config = lib.mkMerge [
    {environment.systemPackages = [pictures];}
    (lib.mkIf config.services.displayManager.sddm.enable {
      environment.systemPackages = [sddm];
      services.displayManager.sddm.theme = lib.mkForce "os-rise";
    })
    (lib.mkIf config.boot.loader.grub.enable {
      boot.loader.grub = {
        theme = lib.mkForce grub;
        splashImage = lib.mkForce null;
        backgroundColor = lib.mkForce null;
        extraInstallCommands = place; # after the theme was copied; a failure here never stops the installation
      };
    })
  ];
}
