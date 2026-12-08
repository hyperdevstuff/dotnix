{ pkgs, ... }:

{
  # udisks2 is enabled system-wide. udiskie mounts removable media when it is
  # plugged in and unmounts it on unplug. No tray icon: the session has no
  # status-notifier host, and plugin notifications go through the native
  # Quickshell notification server.
  #
  # Tie the service to graphical-session.target rather than niri.service so it
  # also starts on the Mango/DMS host, where no niri.service exists.
  systemd.user.services.udiskie = {
    Unit = {
      Description = "Removable media automounter";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.udiskie}/bin/udiskie --no-tray --notify --automount";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
