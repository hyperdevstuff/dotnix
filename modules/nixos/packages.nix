{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    btrfs-progs
    exfatprogs
    ntfs3g
    gptfdisk
    lm_sensors
    smartmontools
    nvme-cli
    powertop
    nvtop
    gh
    jq
    yq
    yt-dlp
    cmake
    ninja
    pkg-config
  ];
}
