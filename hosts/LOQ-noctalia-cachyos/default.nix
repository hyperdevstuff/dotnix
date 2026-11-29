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
  imports = [ ../LOQ-noctalia ];

  system.nixos.tags = [ "cachyos-lts" ];
  boot.kernelPackages = nyxPackages.linuxPackages_cachyos-lts;
  dotnix.memSleepDefault = "deep";
  hardware.nvidia.package = nyxPackages.nvidia_cachyos-lts;
}
