# Every app follows the world. The cockpit writes ~/.config/os-rise/current; here each app is told once to read it.
# Files that Home Manager makes read-only stay as they are: they only gain an include, or a link into that folder.
# Before the first switch the folder is filled with Ink, so nothing ever points at a missing file.
{
  config,
  lib,
  options,
  pkgs,
  ...
}: let
  cfg = config.programs.osRise;
  current = "${config.xdg.configHome}/os-rise/current";
  link = f: config.lib.file.mkOutOfStoreSymlink "${current}/${f}";
  shell = config.xdg.configFile."quickshell/os-rise".source;
  engine = "${shell}/services/themes";
  # Pillow only measures the wallpaper, for how see-through the terminal may be.
  python = pkgs.python3.withPackages (p: [p.pillow]);
  cli = pkgs.writeShellScriptBin "os-rise-theme" ''exec ${python}/bin/python3 ${engine}/os_rise_theme.py "$@"'';

  # GTK 3 reads its files again when the theme's *name* changes, so there are two names (a, b) for the same files.
  gtkThemes = pkgs.runCommandLocal "os-rise-gtk-themes" {} ''
    for mode in dark light; do
      base=${pkgs.adw-gtk3}/share/themes/adw-gtk3
      if [ $mode = dark ]; then base=$base-dark; fi
      for x in a b; do
        d=$out/share/themes/os-rise-$mode-$x
        mkdir -p $d/gtk-3.0 $d/gtk-4.0
        printf '[Desktop Entry]\nType=X-GNOME-Metatheme\nName=OS Rise\n[X-GNOME-Metatheme]\nGtkTheme=os-rise-%s-%s\n' $mode $x >$d/index.theme
        printf '@import url("file://%s");\n@import url("file://%s");\n' "$base/gtk-3.0/gtk.css" "${current}/gtk-3.0.css" >$d/gtk-3.0/gtk.css
        printf '@import url("file://%s");\n' "$base/gtk-4.0/gtk.css" >$d/gtk-4.0/gtk.css
        for v in 3 4; do cp $d/gtk-$v.0/gtk.css $d/gtk-$v.0/gtk-dark.css; done
      done
    done
  '';

  # KDE programs: a colour scheme that points into the folder, chosen by default (their own settings still win).
  kdeColours = pkgs.runCommandLocal "os-rise-kde-colours" {} ''
    mkdir -p $out/share/color-schemes $out/etc/xdg
    ln -s ${current}/OSRise.colors $out/share/color-schemes/OSRise.colors
    printf '[UiSettings]\nColorScheme=OSRise\n' >$out/etc/xdg/kdeglobals
  '';

  has = path: lib.hasAttrByPath path options;
  stylix = has ["stylix" "targets"] && config.stylix.enable;
  # Stylix would write the same files: switch off exactly the targets taken over here.
  stylixOff = lib.optionalAttrs (has ["stylix" "targets"]) {
    stylix.targets = lib.genAttrs (builtins.filter (t: has ["stylix" "targets" t]) ["gtk" "qt" "yazi" "mpv"]) (_: {enable = lib.mkForce false;});
  };
  papirus = lib.hasPrefix "Papirus-" (config.gtk.iconTheme.name or "");
  qtct = file: {
    Appearance = {
      custom_palette = true;
      color_scheme_path = "${current}/${file}";
      style = "Fusion";
      standard_dialogs = "default";
      icon_theme = lib.mkIf (config.gtk.iconTheme != null) (
        if papirus
        then "os-rise"
        else config.gtk.iconTheme.name
      );
    };
    Fonts = lib.mkIf stylix {
      fixed = ''"${config.stylix.fonts.monospace.name},${toString config.stylix.fonts.sizes.applications}"'';
      general = ''"${config.stylix.fonts.sansSerif.name},${toString config.stylix.fonts.sizes.applications}"'';
    };
  };
in {
  options.programs.osRise = {
    themeApps = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Let kitty, yazi, btop, cava, Neovim, GTK, Qt, mpv and the zsh prompt follow the world. Off: they keep today's look, Stylix included.";
    };
    walkerCss = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = lib.literalExpression "../../modules/home/walker/themes/spotlight.css";
      description = "Your Walker theme \"spotlight\"; its colours are then taken from the world and the rest is kept.";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.themeApps) (lib.mkMerge [
    stylixOff
    {
      home.packages = [cli kdeColours];
      home.activation.osRiseApps = lib.hm.dag.entryAfter ["writeBoundary"] ''
        [ -e "${current}/kitty.conf" ] || run ${cli}/bin/os-rise-theme apply ink || true
      '';

      # Last in kitty.conf, so it wins over Stylix and hand-written colours, which stay as the fallback.
      programs.kitty.extraConfig = lib.mkIf config.programs.kitty.enable (lib.mkAfter "include ${current}/kitty.conf\n");

      programs.yazi.theme = lib.mkIf config.programs.yazi.enable {
        flavor = {
          dark = lib.mkForce "os-rise";
          light = lib.mkForce "os-rise";
        };
      };
      programs.btop.settings.color_theme = lib.mkIf config.programs.btop.enable (lib.mkForce "os-rise");
      programs.cava.settings.color = lib.mkIf config.programs.cava.enable (lib.mkForce {theme = "'os-rise'";});
      programs.mpv.config.include = lib.mkIf config.programs.mpv.enable "${current}/mpv.conf";
      programs.zsh.initContent = lib.mkIf config.programs.zsh.enable (lib.mkAfter "source ${engine}/prompt.zsh");

      xdg.configFile = {
        # Harmless without Luciole. What you change in its own Settings goes to settings.toml beside these, and wins.
        "luciole/colors.toml".source = link "luciole/colors.toml";
        "luciole/config.toml".source = link "luciole/config.toml";
        "yazi/flavors/os-rise.yazi" = lib.mkIf config.programs.yazi.enable {source = link "yazi";};
        "btop/themes/os-rise.theme" = lib.mkIf config.programs.btop.enable {source = link "btop.theme";};
        "cava/themes/os-rise" = lib.mkIf config.programs.cava.enable {source = link "cava";};
        # The file's own colours come first as the fallback, then the world's; every other line is kept.
        "walker/themes/spotlight.css" = lib.mkIf (cfg.walkerCss != null) {
          source = lib.mkForce (pkgs.runCommandLocal "spotlight.css" {} ''
            { echo '@import url("file://${pkgs.writeText "walker-fallback.css" (lib.concatStringsSep "\n" (builtins.filter (lib.hasPrefix "@define-color") (lib.splitString "\n" (builtins.readFile cfg.walkerCss))))}");'
              echo '@import url("file://${current}/walker.css");'
              grep -v '^@define-color' ${cfg.walkerCss}; } >$out
          '');
        };
      };

      # Two names for one set of icons: GTK only reads them again when the name changes.
      xdg.dataFile = lib.genAttrs ["icons/os-rise" "icons/os-rise-b"] (_: lib.mkIf papirus {source = link "icons";});

      gtk = {
        enable = true;
        theme = lib.mkForce {
          name = "os-rise-dark-a";
          package = gtkThemes;
        };
        font = lib.mkIf stylix (lib.mkDefault {
          inherit (config.stylix.fonts.sansSerif) package name;
          size = config.stylix.fonts.sizes.applications;
        });
        # GTK 4 apps read this file, at start. Without a theme in it: libadwaita brings its own shapes.
        gtk4.theme = lib.mkForce null;
        gtk4.extraCss = ''@import url("file://${current}/gtk-4.0.css");'';
      };

      qt = {
        enable = true;
        platformTheme.name = lib.mkOverride 60 "qtct";
        qt5ctSettings = qtct "qt5ct.conf";
        qt6ctSettings = qtct "qt6ct.conf";
      };
    }
    (lib.optionalAttrs (has ["programs" "nixvim"]) {
      programs.nixvim = {   # harmless while Nixvim is off (asking whether it is on would be circular)
        extraConfigLuaPost = lib.mkAfter "dofile('${engine}/nvim.lua')";
        plugins.lualine.settings.options.theme = lib.mkForce "auto"; # follows the colours above, live
      };
    })
    {
      programs.neovim.extraLuaConfig = lib.mkIf config.programs.neovim.enable (lib.mkAfter "dofile('${engine}/nvim.lua')");
    }
  ]);
}
