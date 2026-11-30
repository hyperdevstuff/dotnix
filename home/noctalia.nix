{
  config,
  lib,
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
  xdg.configFile."niri/dotnix.kdl".source = ../dotfiles/niri/config.kdl;
  xdg.configFile."niri/shell.kdl".source = ../dotfiles/niri/noctalia.kdl;

  # Seed a writable config so Noctalia can save changes from its Settings UI.
  home.activation.noctaliaSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [[ ! -e ${settingsFile} && ! -L ${settingsFile} ]]; then
      run install -Dm600 ${defaults} ${settingsFile}
    fi
  '';
}
