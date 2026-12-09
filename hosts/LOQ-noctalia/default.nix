{ inputs, pkgs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;
  umbriel = inputs.umbriel.packages.${system};
  luciole = inputs.luciole.packages.${system}.default;
in
{
  imports = [ ../LOQ ];

  system.nixos.tags = [ "LOQ-noctalia" ];
  programs.niri.enable = false;
  programs.umbriel = {
    enable = true;
    package = umbriel.default;
    portalPackage = umbriel.xdg-desktop-portal-umbriel;
  };

  programs.noctalia = {
    enable = true;
    systemd.enable = true;
  };

  services.displayManager.defaultSession = "umbriel";
  hardware.nvidia.powerManagement.finegrained = true;

  # Umbriel's portal configuration prefers Luciole's chooser with GTK fallback.
  xdg.portal.extraPortals = [ luciole ];

  nix.settings = {
    extra-substituters = [ "https://noctalia.cachix.org" ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };
}
