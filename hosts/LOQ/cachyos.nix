{ inputs, pkgs, ... }:

let
  nyx = inputs.nyx;
  nyxPackages = nyx.utils.applyOverlay {
    pkgs = import nyx.inputs.nixpkgs {
      inherit (pkgs.stdenv.hostPlatform) system;
      config.allowUnfree = true;
    };
  };
in
{
  nix.settings = {
    inherit (nyx.nixConfig) extra-substituters extra-trusted-public-keys;
  };

  system.nixos.tags = [ "cachyos-lts" ];
  boot.kernelPackages = nyxPackages.linuxPackages_cachyos-lts;
  hardware.nvidia.package = nyxPackages.nvidia_cachyos-lts;
}
