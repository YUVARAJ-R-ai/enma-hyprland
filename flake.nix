{
  description = "OS Rise: a Quickshell cockpit for Hyprland (Sekiro x Solo Leveling x GoT)";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/release-25.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-25.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
  }: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};
    os-rise-check = pkgs.writeShellApplication {
      name = "os-rise-check";
      runtimeInputs = [pkgs.python3];
      text = ''exec python3 ${self}/tools/os-rise-check "$@"'';
    };
  in {
    homeManagerModules.default = import ./nix/module.nix;
    nixosModules.fingerprint.imports = [./nix/fingerprint/module.nix ./nix/parts/fingerprint-lock.nix];

    packages.${system} = {
      inherit os-rise-check;
      # The exact qs and Quick3D the module ships (same Qt build); tools/qs-test runs on these.
      quickshell = pkgs.quickshell;
      # Holds the hidden test copy (tools/os-rise-shot): cage offers an older window protocol than Hyprland asks for.
      hidden-cage = pkgs.cage.overrideAttrs (o: {
        postPatch = (o.postPatch or "") + ''
          sed -i -E 's/(wlr_xdg_shell_create\([^,]+, )[0-9]+/\16/' cage.c
        '';
      });
      startup-test = import ./nix/tests/startup.nix {inherit pkgs;};   # slow: a virtual computer, a few minutes
      qtquick3d = pkgs.qt6.qtquick3d;
      qmltestrunner = pkgs.qt6.qtdeclarative;   # for tools/test-all
      cinzel = pkgs.cinzel;
      default = os-rise-check;
    };

    checks.${system} = let
      # Evaluate the module in a throwaway home; build only its files (no packages, no activation).
      hm = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [
          self.homeManagerModules.default
          {
            programs.osRise.enable = true;
            programs.osRise.settings.modules.bar.options.clock24h = true;
            programs.kitty.enable = true;
            services.hypridle.enable = true;
            wayland.windowManager.hyprland = {
              enable = true;
              package = null;
              portalPackage = null;
            };
            home.username = "test";
            home.homeDirectory = "/home/test";
            home.stateVersion = "24.11";
          }
        ];
      };
      files = hm.config.home-files;
      hypr = hm.config.wayland.windowManager.hyprland.settings;
    in {
      hm-eval = pkgs.runCommand "os-rise-hm-eval" {} ''
        d=${files}/.config/quickshell/os-rise
        test -f $d/shell.qml || { echo "shell.qml missing"; exit 1; }
        test -f $d/core/Settings.qml || { echo "core missing"; exit 1; }
        test ! -e $d/tests || { echo "tests must not ship"; exit 1; }
        grep -q '"clock24h": *true' $d/defaults.json || { echo "defaults.json wrong"; cat $d/defaults.json; exit 1; }
        test -f $d/colors.json || { echo "colors.json missing"; exit 1; }
        ${pkgs.lib.optionalString (!(builtins.any (pkgs.lib.hasInfix "os-rise-start") hypr.exec-once)) "echo 'exec-once missing'; exit 1"}
        grep -q 'qtquick3d' ${builtins.head (builtins.filter (pkgs.lib.hasInfix "os-rise-start") hypr.exec-once)} || { echo "start script lacks the Quick3D path"; exit 1; }
        ${pkgs.lib.optionalString (!(builtins.elem "borderangle,0" hypr.animations.animation)) "echo 'motion curves missing'; exit 1"}
        grep -q '"current": *"ink"' $d/defaults.json || { echo "default world missing"; exit 1; }
        ${pkgs.lib.optionalString (hypr.decoration.rounding != 12 || hypr.general.gaps_in != 5 || hypr.general."col.active_border" != "rgb(e0a030) rgb(e0a030) 45deg") "echo 'login look is not the world look'; exit 1"}
        ${pkgs.lib.optionalString (!(builtins.elem "SUPER SHIFT, W, global, os-rise:world" hypr.bind)) "echo 'world key missing'; exit 1"}
        ${pkgs.lib.optionalString (!(builtins.elem "SUPER SHIFT, M, global, os-rise:menu" (hypr.bind or []))) "echo 'menu keybind missing'; exit 1"}
        ${pkgs.lib.optionalString (!(builtins.elem "SUPER, Escape, global, os-rise:abort" hypr.bind)) "echo 'abort key missing'; exit 1"}
        grep -q '^ExecStart=.*/env PATH=${pkgs.quickshell}/bin:.*/hypridle$' ${files}/.config/systemd/user/hypridle.service || { echo 'the idle timer cannot find qs'; exit 1; }
        ${pkgs.lib.optionalString (builtins.any (pkgs.lib.hasInfix "roll-") hypr.bind) "echo 'roll binds must be opt-in'; exit 1"}
        ${pkgs.lib.optionalString (!(builtins.elem ", SUPER_L, global, os-rise:summon" hypr.bindo)) "echo 'summon hold missing'; exit 1"}
        ${pkgs.lib.optionalString (hypr.misc.allow_session_lock_restore != true) "echo 'session lock restore missing'; exit 1"}
        ${pkgs.lib.optionalString (hypr.misc.new_window_takes_over_fullscreen != 2 || !(builtins.any (pkgs.lib.hasPrefix "float, initialTitle:^(Save|") hypr.windowrule)) "echo 'file dialogs can open under a window'; exit 1"}
        ${pkgs.lib.optionalString (hm.config.programs.kitty.settings.listen_on != "unix:/tmp/kitty") "echo 'kitty socket missing'; exit 1"}
        touch $out
      '';
      footprint = pkgs.runCommand "os-rise-footprint" {} ''
        size=$(du -sb --dereference ${files}/.config/quickshell/os-rise | cut -f1)
        echo "os-rise shell: $size bytes"
        [ "$size" -lt 5242880 ] || { echo "over the 5 MB footprint budget (spec 5.10)"; exit 1; }
        touch $out
      '';
      rules = pkgs.runCommand "os-rise-rules" {nativeBuildInputs = [pkgs.python3];} ''
        cd ${self}
        python3 tools/os-rise-check --root .
        python3 -m unittest discover -s tools/tests
        touch $out
      '';
    };
  };
}
