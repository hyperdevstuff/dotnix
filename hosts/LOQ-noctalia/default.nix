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

  # Enable the signed cache on stock Linux before building the CachyOS profile.
  nix.settings = {
    extra-substituters = [ "https://nyx-cache.chaotic.cx/" ];
    extra-trusted-public-keys = [ "nyx-cache.chaotic.cx:dJxTrgMC3V3cFfyIiBQDQorG6k1LsqurH/srpMSq7qk=" ];
  };

  systemd.user.services.noctalia = {
    after = [ "niri.service" ];
    partOf = [ "niri.service" ];
  };
}
