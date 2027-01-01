# The startup screen in a virtual computer, with the real SDDM and PAM and a pretend fingerprint sensor.
# Run it after every change to nix/boot or nix/parts/fingerprint-lock.nix, because a mistake there locks the owner out:
#   nix build --no-link -L .#startup-test
{pkgs}: let
  finger = pkgs.runCommandCC "pretend-fprintd" {buildInputs = [pkgs.linux-pam];} ''
    mkdir -p $out/lib/security
    $CC -shared -fPIC -o $out/lib/security/pam_fprintd.so ${./finger.c} -lpam
  '';
  # Two virtual computers side by side: half the waiting.
  half = name: steps: pkgs.testers.runNixOSTest {
    name = "os-rise-startup-${name}";
    nodes.machine = {lib, pkgs, ...}: {
      imports = [../boot ../parts/fingerprint-lock.nix];
      options.home-manager.users = lib.mkOption {type = lib.types.anything;};
      config = {
        _module.args.username = "alice";
        home-manager.users.alice.programs.osRise.enable = true;
        users.users.alice = {
          isNormalUser = true;
          password = "foobar";
        };
        services.fprintd.package = finger;
        services.xserver = {
          enable = true;
          windowManager.icewm.enable = true;
        };
        services.displayManager = {
          defaultSession = "none+icewm";
          sddm = {
            enable = true;
            package = pkgs.kdePackages.sddm;
          };
        };
        virtualisation.memorySize = 1536;
      };
    };
    testScript = ''
      import time

      def logged_in():
          machine.wait_until_succeeds("pgrep -u alice icewm", timeout=40)

      shown = 0
      def page_is_up():
          global shown
          shown += 1
          machine.wait_until_succeeds(f"test $(journalctl -b | grep -c 'Message received from daemon: HostName') -ge {shown}", timeout=90)
          time.sleep(3)

      def again():
          machine.succeed("systemctl restart display-manager")
          machine.wait_until_fails("pgrep -u alice icewm", timeout=30)
          page_is_up()

      machine.start()
      page_is_up()
      machine.screenshot("startup")
      print(machine.succeed("cat /etc/pam.d/sddm; cat /run/current-system/sw/share/sddm/themes/os-rise/theme.conf"))

    '' + steps;
  };
in
  pkgs.linkFarmFromDrvs "os-rise-startup" [
    (half "password" ''
      with subtest("the password goes straight in, the sensor is not asked"):
          before = time.time()
          machine.send_chars("foobar\n")
          logged_in()
          print("password login took", time.time() - before)
          machine.fail("journalctl -b -u display-manager | grep 'Place your right index'")

      with subtest("a wrong password fails, without waiting for a finger"):
          again()
          machine.send_chars("nope\n")
          time.sleep(4)
          machine.screenshot("wrong-password")
          machine.fail("pgrep -u alice icewm")
          machine.fail("journalctl -b -u display-manager | grep 'Place your right index'")
          machine.send_chars("foobar\n")
          logged_in()

      with subtest("Enter and the right finger"):
          again()
          machine.send_chars("\n")
          time.sleep(2)
          machine.screenshot("touch")
          machine.fail("pgrep -u alice icewm")
          machine.succeed("echo right >/tmp/finger")
          logged_in()
    '')
    (half "finger" ''
      with subtest("a wrong finger, then the password"):
          machine.send_chars("\n")
          time.sleep(2)
          machine.succeed("echo wrong >/tmp/finger")
          time.sleep(2)
          machine.screenshot("wrong-finger")
          machine.fail("pgrep -u alice icewm")
          machine.send_chars("foobar\n")
          logged_in()

      with subtest("a password typed while the sensor waits goes in after it"):
          again()
          machine.send_chars("\n")
          time.sleep(2)
          machine.send_chars("foobar\n")
          time.sleep(1)
          machine.screenshot("held")
          logged_in()

      with subtest("nobody gets in with nothing"):
          again()
          machine.send_chars("\n")
          time.sleep(13)
          machine.screenshot("timed-out")
          machine.fail("pgrep -u alice icewm")

      with subtest("sudo and the console know nothing of fingers"):
          machine.fail("grep fprintd /etc/pam.d/sudo /etc/pam.d/login /etc/pam.d/su")
    '')
  ]
