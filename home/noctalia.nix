{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  settingsFile = lib.escapeShellArg "${config.xdg.configHome}/noctalia/config.toml";
  defaults = pkgs.writeText "noctalia-config.toml" ''
    [shell]
    polkit_agent = true
    launch_apps_as_systemd_services = true
  '';
in
{
  xdg.mimeApps.defaultApplications."inode/directory" = [ "dev.noctalia.luciole.desktop" ];

  xdg.configFile."umbriel/config.toml".text = ''
    [include]
    files = ["${osConfig.programs.umbriel.package}/share/umbriel/config.toml"]

    [keybinds]
    "Mod+E" = "spawn luciole"
    "Mod+D" = "spawn noctalia msg panel-toggle launcher"
    "Mod+N" = "spawn noctalia msg panel-toggle control-center"
    "Mod+V" = "spawn noctalia msg panel-toggle clipboard"
    "Mod+Shift+W" = "spawn noctalia msg panel-toggle wallpaper"
    "Mod+Shift+S" = "spawn noctalia msg screenshot-annotate"
    "Mod+Alt+L" = "spawn noctalia msg session lock"
    "Alt+Space" = { action = "spawn hex dictation toggle", repeat = false }
  '';

  # Seed a writable config so Noctalia can save changes from its Settings UI.
  home.activation.noctaliaSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [[ ! -e ${settingsFile} && ! -L ${settingsFile} ]]; then
      run install -Dm600 ${defaults} ${settingsFile}
    fi
  '';
}
