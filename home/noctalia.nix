{
  config,
  lib,
  pkgs,
  ...
}:

let
  settingsFile = "${config.xdg.stateHome}/noctalia/settings.toml";
  python = pkgs.python3.withPackages (p: [ p.tomlkit ]);
in
{
  xdg.mimeApps.defaultApplications."inode/directory" = [ "dev.noctalia.luciole.desktop" ];

  # The compositor config lives in the repository like dotfiles/niri/config.kdl.
  # Noctalia's generated noctalia.toml include is written next to the symlink.
  xdg.configFile."umbriel/config.toml".source = ../dotfiles/umbriel/config.toml;

  # Noctalia overlays its writable settings.toml on these defaults.
  xdg.configFile."noctalia/dotnix.toml".text = ''
    [shell]
    polkit_agent = true
    launch_apps_as_systemd_services = true
    umbriel_overview_type_to_launch_enabled = true
    umbriel_overview_close_on_launch_enabled = true

    [wallpaper]
    directory = ${builtins.toJSON "${config.xdg.userDirs.pictures}/walls"}

    [backdrop]
    enabled = true

    [theme]
    source = "wallpaper"

    [theme.templates]
    builtin_ids = ["umbriel", "luciole"]
  '';

  # Migrate saved template choices from the old Niri/Noctalia profile.
  home.activation.noctaliaSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${python}/bin/python3 ${../scripts/migrate-noctalia-settings.py} ${lib.escapeShellArg settingsFile}
  '';
}
