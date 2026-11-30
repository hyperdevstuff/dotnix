{
  config,
  lib,
  pkgs,
  ...
}:

let
  # notchD owns idle lock, display-off and suspend. swayidle dims the
  # backlight and requests a lock before lid-close or explicit suspend.
  dimAfter = 180;

  brightnessctl = lib.getExe pkgs.brightnessctl;
  timeout = "${pkgs.coreutils}/bin/timeout";
  lockBeforeSleep = pkgs.writeShellScript "notchd-lock-before-sleep" ''
    # The IPC request returns before niri confirms the session lock.
    if ${timeout} -k 0.2s 2s ${pkgs.bash}/bin/bash -c '
      qs=$1
      "$qs" ipc -c notchD call notchD lock || exit 1
      until [[ $("$qs" ipc -c notchD call notchD lockSecure) == true ]]; do
        ${pkgs.coreutils}/bin/sleep 0.05s
      done
    ' -- ${lib.getExe config.programs.quickshell.package}; then
      exit 0
    fi

    # swaylock daemonizes after the compositor acknowledges the lock.
    exec ${timeout} -k 0.2s 2s ${lib.getExe pkgs.swaylock} --daemonize
  '';
in
{
  # Idle handling. swayidle talks to niri over ext-idle-notify-v1, so it works
  # without compositor-specific integration (hypridle is built around Hyprland
  # IPC and is not the right tool here).
  #
  # The unit is parsed by systemd, so a literal `%` has to be written `%%`;
  # swayidle receives `10%` after unescaping.
  systemd.user.services.swayidle = {
    Unit = {
      Description = "Idle backlight dimming and sleep lock hook";
      PartOf = [ "niri.service" ];
      After = [ "niri.service" ];
    };
    Service = {
      ExecStart =
        "${pkgs.swayidle}/bin/swayidle -w "
        + "timeout ${toString dimAfter} '${brightnessctl} -s set 10%%' resume '${brightnessctl} -r' "
        + "before-sleep ${lockBeforeSleep}";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "niri.service" ];
  };
}
