{
  imports = [ ../LOQ ];

  system.nixos.tags = [ "LOQ-noctalia" ];
  programs.noctalia = {
    enable = true;
    systemd.enable = true;
  };

  hardware.nvidia.powerManagement.finegrained = true;

  systemd.user.services.noctalia = {
    after = [ "niri.service" ];
    partOf = [ "niri.service" ];
  };
}
