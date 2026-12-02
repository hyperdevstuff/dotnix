{ config, lib, ... }:

let
  vramDirectory = "/var/tmp/nvidia";
in
{
  options.dotnix.memSleepDefault = lib.mkOption {
    type = lib.types.enum [
      "s2idle"
      "deep"
    ];
    default = "deep";
    description = "Default suspend mode passed to the kernel at boot.";
  };

  config = {
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };

    services.xserver.videoDrivers = [ "nvidia" ];

    hardware.nvidia = {
      # RTX 4050 (Ada) supports the open kernel modules.
      open = true;
      modesetting.enable = true;

      # nvidia-settings is X11-only and of little use on Wayland.
      nvidiaSettings = false;

      # NVIDIA power management for suspend/resume. With the open modules and
      # driver 595+, NixOS defaults kernelSuspendNotifier = true, which sets
      # NVreg_UseKernelSuspendNotifiers=1 and NVreg_PreserveVideoMemoryAllocations=1
      # instead of installing the legacy nvidia-suspend/resume services.
      powerManagement.enable = true;

      # The RTX 4050 has 6141 MiB of VRAM, more than /dev/shm can hold.
      # This NVMe-backed directory supports unnamed temporary files and
      # gives VRAM preservation room without depending on available RAM.
      moduleParams.nvidia.NVreg_TemporaryFilePath = vramDirectory;

      dynamicBoost.enable = true;
    };

    # Btrfs passes NOCOW through to the driver's unnamed snapshot files.
    systemd.tmpfiles.rules = [
      "d ${vramDirectory} 0700 root root -"
      "h ${vramDirectory} - - - - +C"
    ];

    boot.kernelParams = [ "mem_sleep_default=${config.dotnix.memSleepDefault}" ];

    # Niri wiki: stop the driver hoarding VRAM in Wayland compositors.
    # https://github.com/YaLTeR/niri/wiki/Nvidia#high-vram-usage-fix
    environment.etc."nvidia/nvidia-application-profiles-rc.d/50-limit-free-buffer-pool-in-wayland-compositors.json".text =
      builtins.toJSON {
        rules = [
          {
            pattern = {
              feature = "procname";
              matches = "niri";
            };
            profile = "Limit Free Buffer Pool On Wayland Compositors";
          }
        ];
        profiles = [
          {
            name = "Limit Free Buffer Pool On Wayland Compositors";
            settings = [
              {
                key = "GLVidHeapReuseRatio";
                value = 0;
              }
            ];
          }
        ];
      };
  };
}
