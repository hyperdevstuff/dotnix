{
  imports = [ ../LOQ ];

  system.nixos.tags = [ "LOQ-noctalia" ];
  programs.noctalia = {
    enable = true;
    systemd.enable = true;
  };

  systemd.user.services.noctalia = {
    after = [ "niri.service" ];
    partOf = [ "niri.service" ];
  };
}
