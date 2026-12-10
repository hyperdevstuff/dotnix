{
  inputs,
  lib,
  pkgs,
  ...
}:

let
  system = pkgs.stdenv.hostPlatform.system;
  umbriel = inputs.umbriel.packages.${system};
  luciole = inputs.luciole.packages.${system}.default;
in
{
  imports = [ ../LOQ ];

  system.nixos.tags = [ "LOQ-noctalia" ];
  # Umbriel replaces niri here; its compositor config is
  # dotfiles/umbriel/config.toml, linked by home/noctalia.nix.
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

  # Noctalia loads libheif with dlopen when it encounters an AVIF wallpaper.
  systemd.user.services.noctalia.environment.LD_LIBRARY_PATH = lib.makeLibraryPath [ pkgs.libheif ];

  services.displayManager.defaultSession = "umbriel";
  services.gnome.gnome-keyring.enable = true;
  hardware.nvidia.powerManagement.finegrained = true;

  xdg.portal = {
    extraPortals = [ luciole ];
    config.umbriel = {
      default = [
        "umbriel"
        "gtk"
      ];
      "org.freedesktop.impl.portal.FileChooser" = [
        "luciole"
        "gtk"
      ];
      "org.freedesktop.impl.portal.Secret" = "gnome-keyring";
    };
  };

  nix.settings = {
    extra-substituters = [ "https://noctalia.cachix.org" ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };
}
