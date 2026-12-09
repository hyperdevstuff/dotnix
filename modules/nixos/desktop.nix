{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Apply the session fix to the launcher while using the cached compositor.
  niriSession = pkgs.runCommandLocal "niri-session" { } ''
    mkdir -p "$out/bin"
    substitute ${config.programs.niri.package}/bin/niri-session "$out/bin/niri-session" \
      --replace-warn 'systemctl --user import-environment' \
        '${pkgs.dbus}/bin/dbus-update-activation-environment --systemd --all'
    chmod +x "$out/bin/niri-session"
  '';

  sessionCommand =
    if config.programs.niri.enable then
      "${niriSession}/bin/niri-session"
    else
      lib.getExe' config.programs.umbriel.package "start-umbriel";

  # Load KDE's platform theme and Breeze alongside the cached Dolphin binary.
  kde = pkgs.kdePackages;
  dolphin = pkgs.symlinkJoin {
    name = "dolphin-themed";
    paths = [ kde.dolphin ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm "$out/bin/dolphin"
      makeWrapper ${kde.dolphin}/bin/dolphin "$out/bin/dolphin" \
        --set QT_QPA_PLATFORMTHEME kde \
        --prefix QT_PLUGIN_PATH : ${kde.plasma-integration}/lib/qt-6/plugins \
        --prefix QT_PLUGIN_PATH : ${kde.breeze}/lib/qt-6/plugins

      for service in share/dbus-1/services/org.kde.dolphin.FileManager1.service \
                     share/systemd/user/plasma-dolphin.service; do
        rm "$out/$service"
        substitute "${kde.dolphin}/$service" "$out/$service" \
          --replace-fail "${kde.dolphin}/bin/dolphin" "$out/bin/dolphin"
      done
    '';
  };
in
{
  programs.niri = {
    enable = lib.mkDefault true;

    # Nautilus is only needed for the GNOME portal's file chooser.
    # We use the GTK portal instead, so skip the Nautilus closure.
    useNautilus = false;
  };

  programs.kdeconnect.enable = true;
  programs.localsend.enable = true;

  # Swap CapsLock and Escape below the display server. Sekiro (and other
  # DirectInput games) reads raw scancodes, so an XKB keysym swap such as
  # niri's "caps:swapescape" never reaches them. keyd rewrites the events at
  # the evdev level, so every client - Wayland, Xwayland and Wine - sees the
  # same swapped keys. This is a real swap, so the niri config must NOT also
  # set "caps:swapescape"; the two would cancel each other out.
  services.keyd = {
    enable = true;
    keyboards.default = {
      ids = [ "*" ];
      settings.main = {
        capslock = "esc";
        esc = "capslock";
      };
    };
  };

  services.greetd = {
    enable = true;
    useTextGreeter = true;

    settings.default_session = {
      command = "${pkgs.tuigreet}/bin/tuigreet --time --time-format '%I:%M %p' --greeting 'Welcome to nixos' --asterisks --remember --remember-user-session --cmd ${sessionCommand}";
      user = "greeter";
    };
  };

  security = {
    polkit.enable = true;
    rtkit.enable = true;

    # Native Quickshell lock screen uses a dedicated PAM service. swaylock is
    # still installed as a recovery fallback and keeps its own service.
    pam.services.quickshell = { };
    pam.services.swaylock = { };

    # `passwd` uses its own PAM service, so without this the login keyring keeps
    # the old password after a password change and Chromium/Electron apps block
    # on the locked keyring. With it, pam_gnome_keyring re-encrypts the keyring.
    pam.services.passwd.enableGnomeKeyring = true;
  };

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  services = {
    upower.enable = true;
    power-profiles-daemon.enable = true;

    # MTP/PTP cameras and phones for GTK apps, plus the gvfs mount under
    # /run/user/$UID/gvfs. The lean build still carries libmtp (the mtp/GVfs
    # MTP backend); gnome.gvfs would only add cloud mounts via
    # gnome-online-accounts and gcr. The module also installs libmtp's udev
    # rules so the device is accessible without a root-owned bus.
    gvfs = {
      enable = true;
      package = pkgs.gvfs;
    };
  };

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
  };

  environment.systemPackages =
    with pkgs;
    [
      # Launch JACK clients with pw-jack to load the PipeWire JACK libraries.
      config.services.pipewire.package.jack
      foot
      kitty
      ghostty
      swaylock
      wl-clipboard
      cliphist
      grim
      slurp
      swappy
      wl-mirror
      brightnessctl
      overskride
      playerctl
      pavucontrol
      networkmanagerapplet
      libnotify
      xdg-utils
      adwaita-icon-theme
      papirus-icon-theme
    ]
    ++ lib.optionals config.programs.niri.enable [
      # Resolve niri-session to the same launcher from the greeter and the profile.
      (lib.hiPrio niriSession)
      xwayland-satellite
    ]
    ++ lib.optionals (config.programs.niri.enable && !config.programs.dux-shell.enable) [
      dolphin
      # Link the MTP KIO worker and its org.kde.kmtpd5 D-Bus service.
      kde.kio-extras
    ];
}
