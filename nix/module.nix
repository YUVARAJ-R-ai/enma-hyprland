# OS Rise home-manager module. Off by default; enabling it adds the cockpit config, its
# Hyprland autostart, keys and the login-time window look and motion of one world. Nothing else on the system changes
# (system-level pieces arrive as patches in nix/diffs/).
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.osRise;

  # Every nix/parts/*.nix is one more home-manager module (apps, lock, ...).
  parts = lib.optionals (builtins.pathExists ./parts) (map (f: ./parts + "/${f}")
    (builtins.filter (lib.hasSuffix ".nix") (builtins.attrNames (builtins.readDir ./parts))));

  # Pictures of the personal worlds live in ~/.local/share/os-rise/worlds; their colours and shape are in the
  # repo as recipes, which is all the login look needs.
  recipes = ../tools/worlds/recipes;
  world = builtins.fromJSON (builtins.readFile (
    if cfg.world == "ink"
    then ../shell/worlds/ink/world.json
    else recipes + "/${cfg.world}.json"
  ));
  worldIds = ["ink"] ++ map (lib.removeSuffix ".json") (builtins.filter (lib.hasSuffix ".json") (builtins.attrNames (builtins.readDir recipes)));
  # mkForce on each value: they replace the host's own, and nothing else in the same sections is touched.
  forced = lib.mapAttrsRecursive (_: lib.mkForce);
  settings = lib.recursiveUpdate {modules.world.options.current = cfg.world;} cfg.settings;

  stylixColors = lib.attrByPath ["lib" "stylix" "colors"] null config;
  stylixImage = lib.attrByPath ["stylix" "image"] null config;
  # Panel glass (spec 5.8.6): a pre-blurred copy of the wallpaper, made once at build time.
  glass =
    if cfg.glass && cfg.followStylix && stylixImage != null
    then
      pkgs.runCommand "os-rise-glass.jpg" {nativeBuildInputs = [pkgs.imagemagick];} ''
        magick "${stylixImage}[0]" -resize 1920x1080^ -gravity center -extent 1920x1080 -blur 0x24 -quality 80 jpg:$out
      ''
    else null;
  # Stylix base16 -> cockpit palette. The red/blue roles are fixed in Theme.qml and never come from here.
  colors =
    (
      if cfg.followStylix && stylixColors != null
      then
        with stylixColors; {
          ink = "#${base00}";
          panel = "#${base01}";
          line = "#${base02}";
          muted = "#${base04}";
          paper = "#${base05}";
          amber = "#${base0A}";
        }
      else {}
    )
    // lib.optionalAttrs (cfg.followStylix && stylixImage != null) {wallpaper = toString stylixImage;}
    // lib.optionalAttrs (glass != null) {glass = "file://${glass}";};

  shell = pkgs.runCommand "os-rise-shell" {} ''
    cp -r ${../shell} $out
    chmod -R u+w $out
    rm -rf $out/tests
    cp ${pkgs.writeText "defaults.json" (builtins.toJSON settings)} $out/defaults.json
    cp ${pkgs.writeText "colors.json" (builtins.toJSON colors)} $out/colors.json
  '';

  # The exact qs + Quick3D from one nixpkgs (one Qt build), and the Python the helpers use.
  start = pkgs.writeShellScript "os-rise-start" ''
    export QML_IMPORT_PATH=${pkgs.qt6.qtquick3d}/lib/qt-6/qml''${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}
    export OS_RISE_PYTHON=${pkgs.python3.withPackages (p: [p.pillow])}/bin/python3
    export OS_RISE_QS=${cfg.package}/bin/qs
    export OS_RISE_YTDLP=${pkgs.yt-dlp}/bin/yt-dlp
    export OS_RISE_PWDUMP=${pkgs.pipewire}/bin/pw-dump
    export OS_RISE_MPRIS=${pkgs.mpvScripts.mpris}/share/mpv/scripts/mpris.so
    ${lib.optionalString cfg.helper.enable ''
      export OS_RISE_LLAMA=${pkgs.callPackage ./helper-engine.nix {}}/bin/llama-server
      export OS_RISE_HELPER_MODEL=${lib.escapeShellArg cfg.helper.model}
    ''}
    exec ${cfg.package}/bin/qs -c os-rise "$@"
  '';
  cockpitMcp = pkgs.writeShellScriptBin "os-rise-cockpit-mcp" ''
    export OS_RISE_QS_ARGS="${cfg.package}/bin/qs -c os-rise"
    exec ${pkgs.python3}/bin/python3 ${../tools/cockpit-mcp} "$@"
  '';
  ask = pkgs.writeShellScriptBin "ask" ''
    export OS_RISE_QS_ARGS="${cfg.package}/bin/qs -c os-rise" PATH="$PATH:${lib.makeBinPath [pkgs.ripgrep pkgs.git]}"
    exec ${pkgs.python3}/bin/python3 ${../tools/ask} "$@"
  '';
  agentScreen = pkgs.writeShellScriptBin "os-rise-agent-screen" ''
    exec ${pkgs.bash}/bin/bash ${../tools/agent-screen} "$@"
  '';

  # Cockpit keys -> Hyprland global shortcuts (no process per press). Chosen to be free in the
  # owner's binds; the ones that replace Walker / the old overview are released by patch 12.
  defaultKeys = {
    menu = cfg.menuBind;
    cmdline = "SUPER, D";
    quick = "SUPER, A";
    center = "SUPER, N";
    crew = "SUPER, C";
    hunter = "SUPER, U";
    storehouse = "SUPER, B";
    telemetry = "SUPER, R";
    phone = "SUPER, comma";
    overview = "SUPER, TAB";
    abort = "SUPER, Escape";
    lock = "SUPER ALT, L";
    approve = "SUPER, grave";
    deny = "SUPER SHIFT, grave";
    world = "SUPER SHIFT, W";
    picture = "SUPER CTRL, W";
    mode = "SUPER ALT, D";
    shape = "SUPER, I"; # a tap on Super does the same (modules/cockpit)
    music = "SUPER, M";
    pomodoro = "SUPER ALT, Space";
    pomodoro-skip = "SUPER ALT, period";
    pomodoro-more = "SUPER ALT, equal";
    pomodoro-less = "SUPER ALT, minus";
    lens = "SUPER ALT, G";
    display = "SUPER ALT, P";
    helper = "SUPER ALT, A";
  };
  keys = lib.filterAttrs (_: v: v != null) (defaultKeys // cfg.keys);
  rollKeys = lib.concatLists (lib.mapAttrsToList (k: d: ["SUPER SHIFT, ${k}, global, os-rise:roll-${d}"])
    {left = "l"; right = "r"; up = "u"; down = "d"; h = "l"; l = "r"; k = "u"; j = "d";});
in {
  imports = parts;

  options.programs.osRise = {
    enable = lib.mkEnableOption "the OS Rise cockpit (Quickshell)";

    package = lib.mkPackageOption pkgs "quickshell" {};

    settings = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      example = lib.literalExpression ''{ modules.bar.options.clock24h = true; }'';
      description = ''
        Nix defaults layer, same shape as ~/.config/os-rise/settings.json. The menu's
        "Pin to Nix" button prints this attribute set.
      '';
    };

    world = lib.mkOption {
      type = lib.types.enum worldIds;
      default = "ink";
      description = ''
        The world (theme) used until another is chosen in the cockpit. All but "ink" are personal: their
        pictures must be in ~/.local/share/os-rise/worlds (tools/install-worlds); without them the cockpit shows Ink.
      '';
    };

    motion = lib.mkOption {
      type = lib.types.enum ["world" "snap" "glide" "weight"];
      default = "world";
      description = "Window curves at login; \"world\" takes the world's own (the menu can switch them live).";
    };

    followStylix = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Take the cockpit palette from Stylix instead of the built-in ink one (never the fixed red/blue roles).";
    };

    glass = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "With followStylix: build a blurred copy of the Stylix wallpaper for panel glass (build time only).";
    };

    menuBind = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "SUPER SHIFT, M";
      description = "Hyprland key (MODS, KEY) that opens the customization menu; null for none.";
    };

    keys = lib.mkOption {
      type = lib.types.attrsOf (lib.types.nullOr lib.types.str);
      default = {};
      example = {
        hunter = "SUPER ALT, H";
        phone = null;
      };
      description = "Override cockpit keys by name (\"MODS, KEY\"); null removes one.";
    };

    rollBinds = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Route the keyboard window moves (Super+Shift+arrows / hjkl) through the 3D roll. Off until
        the nested spike passes (spec 6.3); patch 12 then drops the plain movewindow binds.
      '';
    };

    agentScreen = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install cage and wtype for the agents' own screen and typing (a few MB).";
    };

    phoneMirror = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install scrcpy for the phone screen.";
    };

    helper = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "The small AI in the dock (Super+Alt+A) and in the terminal (ask). It runs on this computer and only while it is used.";
      };
      model = lib.mkOption {
        type = lib.types.str;
        default = "${config.home.homeDirectory}/models/copilot/Qwen3.5-4B-Q4_K_M.gguf";
        description = "The model file (GGUF). It is not downloaded for you.";
      };
    };

    kittyLive = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Let the cockpit recolour running kitty windows (remote control over a socket).";
    };

    autostart = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Start the cockpit from Hyprland exec-once.";
    };
  };

  config = lib.mkIf cfg.enable {
    xdg.configFile."quickshell/os-rise".source = shell;

    # Kanji use Noto Serif CJK JP, already installed system-wide: no extra disk (spec 5.10).
    home.packages =
      [cfg.package pkgs.cinzel pkgs.jetbrains-mono cockpitMcp agentScreen]
      ++ lib.optional cfg.helper.enable ask
      ++ lib.optionals cfg.agentScreen [pkgs.cage pkgs.wtype]
      ++ lib.optionals cfg.phoneMirror [pkgs.scrcpy];

    # So a question may hold ? and * without quotes.
    programs.zsh.shellAliases = lib.mkIf cfg.helper.enable {ask = "noglob ask";};

    wayland.windowManager.hyprland.settings = {
      exec-once = lib.mkIf cfg.autostart ["${start}"];
      bind = lib.mapAttrsToList (name: key: "${key}, global, os-rise:${name}") keys ++ lib.optionals cfg.rollBinds rollKeys;
      # Hold Super: the cockpit; let go to put it away. Hyprland compares the modifiers from before the key press,
      # so the hold has none (`SUPER, SUPER_L` never fires on press).
      # `o` = long press (input:repeat_delay); any other key cancels it, but a mouse button doesn't.
      bindo = [", SUPER_L, global, os-rise:summon"];
      # `i`: Hyprland may or may not count Super itself as held when it is let go. `global` reports every press and release;
      # `event` only a release with no other key in between, which is a tap: it opens the dock.
      bindri = [", SUPER_L, event, os-rise-tap" ", SUPER_L, global, os-rise:summon-hide"];
      # The laptop's own screen key.
      bindl = [", XF86Display, global, os-rise:display"];
      bindel = [
        ", XF86MonBrightnessUp, global, os-rise:brightness-up"
        ", XF86MonBrightnessDown, global, os-rise:brightness-down"
      ];
      # If the cockpit ever dies while the Gate is locked, a restarted cockpit can take the lock over.
      misc.allow_session_lock_restore = true;
      # A new window never opens hidden under a full-screen or maximised one: that one steps back to its normal size.
      misc.new_window_takes_over_fullscreen = lib.mkDefault 2;
      # Super+drag or resize is not a hold; a drag also lights up the landing place (modules/frames).
      # Non-consuming: the host's own Super+mouse binds still move and resize.
      bindn = [
        "SUPER, mouse:272, global, os-rise:super-mouse"
        "SUPER, mouse:273, global, os-rise:super-mouse"
        "SUPER, mouse:272, global, os-rise:drag"
      ];
      # mkForce replaces the ZaneyOS animChoice lists instead of concatenating with them.
      animations = lib.mkForce (import ./hyprland/motion.nix (
        if cfg.motion == "world"
        then world.motion
        else cfg.motion
      ));
      inherit (forced (import ./hyprland/look.nix lib world)) general decoration;
      # Last, so they win over the host's rules: windows are solid. Only the terminal and Luciole are glass: they draw their own
      # see-through ground, and the blur behind is of the wallpaper alone (look.json: xray), which Hyprland keeps instead of redrawing.
      # Save and open dialogs float over their app. Chrome draws its own and never says whose they are, so Hyprland tiled them, under a maximised Chrome.
      windowrule = lib.mkAfter (["opacity 1.0 1.0, class:.*" "noblur, class:negative:^(kitty|dev\\.noctalia\\.luciole.*)$"]
        ++ map (rule: "${rule}, initialTitle:^(Save|Open|Select|Choose|Upload)( (File|Files|Folder|Folders|As).*)?$") ["float" "size 60% 65%" "center"]);
      # The cockpit animates its own surfaces.
      layerrule = ["noanim, ^os-rise.*"];
    };

    programs.kitty.settings = lib.mkIf (cfg.kittyLive && config.programs.kitty.enable) {
      allow_remote_control = lib.mkDefault "socket-only";
      listen_on = lib.mkDefault "unix:/tmp/kitty";
    };
  };
}
