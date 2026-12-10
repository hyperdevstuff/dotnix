{
  config,
  lib,
  pkgs,
  ...
}:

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
    description = "Memory sleep mode used at boot and for systemd suspend.";
  };

  config = {
    hardware.graphics = {
      enable = true;
      enable32Bit = true;

      # The panel is driven by the Intel iGPU, so VA-API has to come from an
      # Intel driver. Without intel-media-driver (iHD) Chromium/Electron only
      # finds the NVIDIA driver in /run/opengl-driver/lib/dri and vaInitialize
      # fails with "unknown libva error". libva is patched to search that
      # directory first, so installing iHD is all that is needed.
      extraPackages = [ pkgs.intel-media-driver ];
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

      # The Intel GPU drives the panel in firmware Hybrid mode. Keep the
      # NixOS offload wrapper available on all LOQ profiles for games.
      prime = {
        intelBusId = "PCI:0@0:2:0";
        nvidiaBusId = "PCI:1@0:0:0";
        offload.enable = true;
        offload.enableOffloadCmd = true;
      };
    };

    # Btrfs passes NOCOW through to the driver's unnamed snapshot files.
    systemd.tmpfiles.rules = [
      "d ${vramDirectory} 0700 root root -"
      "h ${vramDirectory} - - - - +C"
    ];

    boot.kernelParams = [ "mem_sleep_default=${config.dotnix.memSleepDefault}" ];

    # Ask systemd to select the same memory sleep mode before writing to
    # /sys/power/state. Using only mem also prevents a fallback to freeze.
    systemd.sleep.settings.Sleep = {
      MemorySleepMode = config.dotnix.memSleepDefault;
      SuspendState = "mem";
    };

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
          {
            pattern = {
              feature = "procname";
              matches = "umbriel";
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
