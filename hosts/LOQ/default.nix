{
  config,
  lib,
  pkgs,
  username,
  ...
}:

let
  systemdBootModule = "system/boot/loader/systemd-boot/systemd-boot.nix";
in
{
  disabledModules = [ systemdBootModule ];

  imports = [
    (
      { modulesPath, pkgs, ... }@args:
      import (modulesPath + "/${systemdBootModule}") (
        args
        // {
          pkgs = pkgs // {
            # Set the timestamp before NixOS hashes the entry and selects its ID.
            replaceVarsWith =
              attrs:
              pkgs.replaceVarsWith (
                if (attrs.name or "") == "systemd-boot" then
                  attrs
                  // {
                    postBuild = (attrs.postBuild or "") + ''
                      substituteInPlace "$target" --replace-fail 'strftime("%F")' 'strftime("%F %R")'
                    '';
                  }
                else
                  attrs
              );
          };
        }
      )
    )
    ./hardware-configuration.nix
    ./storage.nix
    ./cachyos.nix
    ../../modules/nixos/base.nix
    ../../modules/nixos/nvidia.nix
    ../../modules/nixos/desktop.nix
    ../../modules/nixos/packages.nix
    ../../modules/nixos/steam.nix
    ../../modules/nixos/gaming.nix
  ];

  networking.hostName = "LOQ";

  # Give the dotnix layout its own path so both desktops can share a home.
  systemd.user.services.niri.environment.NIRI_CONFIG = lib.mkIf (!config.programs.dux-shell.enable) (
    "${config.home-manager.users.${username}.xdg.configHome}/niri/dotnix.kdl"
  );
  networking.hosts."0.0.0.0" = [ "ingest.t3.codes" ];

  # Parallel source builds can fill RAM and swap, causing earlyoom to
  # terminate the Nix client before the system build completes.
  nix.settings = {
    max-jobs = 2;
    cores = 8;
  };

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 10;

  # The SPD5118 RAM temperature sensor fails to resume on this laptop
  # ("spd5118 0-0050: PM: dpm_run_callback(): spd5118_resume [spd5118]
  # returns -6") and adds several seconds to every resume. It is only a
  # monitoring sensor, so keep the driver from binding.
  boot.blacklistedKernelModules = [ "spd5118" ];

  # The built-in AT keyboard hangs off i8042/serio0, whose wakeup source is
  # disabled by default; only the USB (ITE) keyboard and the power button
  # could wake the machine. Enable serio0 so any built-in key wakes it.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="serio", KERNEL=="serio0", ATTR{power/wakeup}="enabled"
  '';

  # The NTFS data disk that held the music library is not attached to this
  # fresh install, so the mount is disabled for now. Re-enable this block
  # (and home/music.nix plus the music aliases in home/shell.nix) after
  # verifying the disk's UUID with `lsblk -f`:
  #
  #   fileSystems."/mnt/library" = {
  #     device = "/dev/disk/by-uuid/DE5E56785E564A03";
  #     fsType = "ntfs3";
  #     options = [
  #       "nofail"
  #       "noauto"
  #       "x-systemd.automount"
  #       "x-systemd.idle-timeout=15min"
  #       "uid=1000"
  #       "gid=100"
  #       "iocharset=utf8"
  #       "umask=0022"
  #     ];
  #   };

  time.timeZone = "Asia/Kolkata";

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.glibcLocales = pkgs.glibcLocalesUtf8;

  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  users.users.${username} = {
    isNormalUser = true;
    description = "Hyper";
    extraGroups = [
      "networkmanager"
      "wheel"
      "video"
      "render"
    ];
    shell = pkgs.fish;
  };

  system.stateVersion = "26.05";
}
