{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  python = pkgs.python3.withPackages (p: [ p.pygobject3 ]);
in
{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "niri-window-launcher";
      runtimeInputs = [
        osConfig.programs.niri.package
        pkgs.fuzzel
      ] ++ lib.optional osConfig.programs.mango.enable osConfig.programs.mango.package;
      text = ''
        export GI_TYPELIB_PATH=${pkgs.glib}/lib/girepository-1.0''${GI_TYPELIB_PATH:+:$GI_TYPELIB_PATH}
        exec ${python}/bin/python3 ${../dotfiles/bin/niri-window-launcher.py}
      '';
    })
  ];
  # Both dotnix.kdl and the writable Dux config load this fragment.
  xdg.configFile."niri/dotnix-window-launcher.kdl".text = ''
    // Gamescope gives Lutris games a consistent ID without matching the library.
    window-rule {
      match app-id=r#"^steam_app_[0-9]+$"#
      match app-id="^gamescope$"
      match app-id=r#"(?i)^silksong(\.exe)?$"#
      match title=r#"(?i)^(Hollow Knight[: ]+)?Silksong$"#
      match app-id="^mpv$"
      variable-refresh-rate true
    }

    binds {
      Mod+Shift+Space repeat=false hotkey-overlay-title="Find a window or launch an app" {
        spawn "niri-window-launcher"
      }
    }
  '';

  # niri only applies `open-floating` window rules when a window first maps.
  # Browser OAuth/Google sign-in pop-ups set their real title afterwards, so
  # this event-stream helper floats them once the title appears.
  home.file.".local/bin/niri-float-popups".source = ../dotfiles/bin/niri-float-popups;
  home.file.".local/bin/niri-float-popups".executable = true;

  systemd.user.services.niri-float-popups = {
    Unit = {
      Description = "Float late-titled OAuth/sign-in pop-ups";
      PartOf = [ "niri.service" ];
      After = [ "niri.service" ];
    };
    Service = {
      ExecStart = "${config.home.homeDirectory}/.local/bin/niri-float-popups";
      Environment = [
        "PATH=${pkgs.jq}/bin:${pkgs.niri}/bin:/run/current-system/sw/bin"
      ];
      Restart = "always";
      RestartSec = 2;
    };
    Install.WantedBy = [ "niri.service" ];
  };
}
