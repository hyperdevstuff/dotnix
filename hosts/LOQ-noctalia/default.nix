{
  imports = [ ../LOQ ];

  system.nixos.tags = [ "LOQ-noctalia" ];
  programs.noctalia = {
    enable = true;
    systemd.enable = true;
  };

  hardware.nvidia = {
    prime = {
      intelBusId = "PCI:0@0:2:0";
      nvidiaBusId = "PCI:1@0:0:0";
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
    };
    powerManagement.finegrained = true;
  };

  systemd.user.services.noctalia = {
    after = [ "niri.service" ];
    partOf = [ "niri.service" ];
  };
}
