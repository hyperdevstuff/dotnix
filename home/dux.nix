{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  settingsDir = lib.escapeShellArg "${config.xdg.configHome}/dms";
  setupPath = lib.makeBinPath [
    osConfig.programs.dux-shell.package
    osConfig.programs.niri.package
    pkgs.coreutils
  ];
  defaults = pkgs.writeText "dux-settings.json" (
    builtins.toJSON {
      lockBeforeSuspend = true;
      blurWallpaperOnOverview = true;
    }
  );
in
{
  # Same tracked niri config as the LOQ profile; Dux's shell fragment pulls in
  # the writable dms/ fragments instead of notchD's shell.kdl.
  xdg.configFile."niri/config.kdl".source = ../dotfiles/niri/config.kdl;
  xdg.configFile."niri/shell.kdl".source = ../dotfiles/niri/dux.kdl;

  # DMS owns the dms/*.kdl fragments and rewrites them from its UI. Deploy the
  # stock set once; later activations leave the writable files alone.
  home.activation.duxNiri = lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
    run env PATH=${setupPath} \
      XDG_CONFIG_HOME=${lib.escapeShellArg config.xdg.configHome} \
      ${pkgs.bash}/bin/bash ${../scripts/setup-dux-niri}
  '';

  xdg.mimeApps.defaultApplications."inode/directory" = [ "dev.duxlabs.files.desktop" ];

  # Match LOQ's lock-before-sleep behavior on first launch. DMS owns the
  # writable settings file so preferences can be changed from its UI.
  home.activation.duxSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [[ ! -e ${settingsDir}/settings.json && ! -L ${settingsDir}/settings.json ]]; then
      run install -Dm600 ${defaults} ${settingsDir}/settings.json
    fi
  '';
}
