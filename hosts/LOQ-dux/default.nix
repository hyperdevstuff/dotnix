{ lib, pkgs, ... }:

{
  imports = [ ../LOQ ];

  system.nixos.tags = [ "LOQ-dux" ];
  programs.dux-shell.enable = true;

  # Keep the stock derivations to use the Nixpkgs binary cache.
  environment.systemPackages = with pkgs; [
    dux-search
    dux-gop
  ];
  systemd.packages = [ pkgs.dux-search ];

  # extraPortals also installs the package and registers its D-Bus services.
  xdg.portal.extraPortals = [ pkgs.dux-files ];
  xdg.portal.config.niri."org.freedesktop.impl.portal.FileChooser" = lib.mkForce [
    "dfiles"
    "gtk"
  ];

  # The packaged unit starts with graphical-session.target. Keep its lifetime
  # tied to niri and use the session's PATH to find Quickshell and launch apps.
  systemd.user.services.dms = {
    after = [
      "niri.service"
      "dsearch.service"
    ];
    partOf = [ "niri.service" ];
    enableDefaultPath = false;
    # DMS uses TERMINAL for Terminal=true entries such as btop.
    environment.TERMINAL = "kitty";
  };

  # Dux Search maintains its index only during the Dux graphical session.
  systemd.user.services.dsearch = {
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    enableDefaultPath = false;
  };
}
