{ pkgs, ... }:

{
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    # Deduplicate on the scheduled timer so downloads and rebuilds can finish first.
    auto-optimise-store = false;
    # Nix defaults this to 1 MiB; transfers can stall when the buffer fills (Nix manual).
    download-buffer-size = 67108864; # 64 MiB
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  nix.optimise.automatic = true;

  # Store optimisation already uses these priorities in the NixOS module.
  systemd.services.nix-gc.serviceConfig = {
    CPUSchedulingPolicy = "idle";
    IOSchedulingClass = "idle";
  };

  nixpkgs.config.allowUnfree = true;

  programs = {
    dconf.enable = true;
    fish.enable = true;
    nh = {
      enable = true;
      flake = "/home/hyper/dotnix";
    };
    nix-ld.enable = true;
    nix-ld.libraries = with pkgs; [
      libxcb
      wayland
      libunwind
      # Native Linux games (Unity/Unreal) dlopen these at runtime rather than
      # linking them, so they have to be reachable through nix-ld too.
      # Without libX11 the SDL x11 driver fails with "x11 not available".
      libX11
      libXext
      libXcursor
      libXrandr
      libXi
      libXfixes
      libXrender
      libGL
      vulkan-loader
      libxkbcommon
      SDL2
      libpulseaudio
      alsa-lib
    ];
    zsh.enable = true;
  };

  environment.systemPackages = with pkgs; [
    git
    vim
    neovim
    wget
    curl
    btop
    fastfetch
    tree
    ripgrep
    fd
    bat
    unzip
    zip
    file
    which
    less
    pciutils
    usbutils
    lsof
    nix-output-monitor
    nix-tree
    mcp-nixos
  ];

  environment.variables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    PAGER = "less";
  };

  console.keyMap = "us";

  networking.networkmanager.enable = true;

  hardware.bluetooth = {
    enable = true;
  };

  # Lid close suspends through logind. Each desktop handles pre-sleep
  # locking via a logind delay inhibitor.
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "suspend";
  };

  services = {
    fstrim.enable = true;
    fwupd.enable = true;
    udisks2.enable = true;
    # Intel 12th gen: let thermald throttle gracefully before the firmware
    # hits hard limits. Helps battery and sustained boost clocks.
    thermald.enable = true;
    # With 11 GB RAM, kill memory hogs before the kernel OOM killer stalls
    # the whole session.
    earlyoom = {
      enable = true;
      extraArgs = [
        "--avoid"
        "^(niri|umbriel|quickshell|[.]quickshell-wra|noctalia|[.]noctalia-wrapp|dms|[.]dms-wrapped|nix-daemon)$"
      ];
    };
  };

  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-color-emoji
    dejavu_fonts
    liberation_ttf
    roboto
    inter
    (pkgs.callPackage ../../pkgs/google-sans-flex.nix { })
    nerd-fonts.jetbrains-mono
  ];
}
