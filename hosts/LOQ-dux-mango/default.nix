{
  config,
  lib,
  pkgs,
  username,
  ...
}:

let
  systemctl = "${pkgs.systemd}/bin/systemctl";
  mango = lib.getExe config.programs.mango.package;

  startSession = pkgs.writeShellScript "start-mango-session" ''
    set -e
    ${pkgs.dbus}/bin/dbus-update-activation-environment --systemd --all
    exec ${systemctl} --user start mango-session.target
  '';

  session = pkgs.writeShellScript "mango-session" ''
    export XDG_CURRENT_DESKTOP=mango XDG_SESSION_DESKTOP=mango XDG_SESSION_TYPE=wayland
    trap '${systemctl} --user stop mango-session.target' EXIT
    ${mango}
  '';
in
{
  imports = [ ../LOQ ];

  system.nixos.tags = [ "LOQ-dux-mango" ];
  programs.mango.enable = true;
  programs.dux-shell.enable = true;

  services.greetd.settings.default_session.command = lib.mkForce ''
    ${pkgs.tuigreet}/bin/tuigreet --time --asterisks --remember --cmd ${session}
  '';

  systemd.user.targets.mango-session = {
    description = "Mango Wayland session";
    bindsTo = [ "graphical-session.target" ];
    wants = [ "graphical-session-pre.target" ];
    after = [ "graphical-session-pre.target" ];
  };

  systemd.user.services.dms = {
    partOf = [ "graphical-session.target" ];
    enableDefaultPath = false;
    environment.TERMINAL = "kitty";
  };

  home-manager.users.${username}.xdg.configFile."mango/config.conf".source = pkgs.writeTextFile {
    name = "mango.conf";
    checkPhase = ''
      ${mango} -c "$target" -p
    '';
    text = ''
      exec_once=${startSession}
      cursor_theme=Bibata-Modern-Classic
      cursor_size=20
      tag_rule=id:1,layout_name:tile

      # Enable adaptive sync and inhibit idle for fullscreen games from any launcher.
      monitor_rule=name:^eDP-1$,vrr:0
      window_rule=app_id:.*,vrr_only_fullscreen:1
      idle_inhibit_when_fullscreen=1

      # Keep recognized games awake while focused, including in windowed mode.
      window_rule=app_id:(?i)^(steam_app_[0-9]+|gamescope|silksong(\.exe)?)$,idle_inhibit_when_focus:1
      window_rule=title:(?i)^(Hollow Knight[: ]+)?Silksong$,idle_inhibit_when_focus:1

      bind=SUPER,space,spawn,dms ipc call spotlight toggle
      bind=SUPER,Return,spawn,kitty
      bind=SUPER,v,spawn,dms ipc call clipboard toggle
      bind=SUPER+ALT,l,spawn,dms ipc call lock lock

      bind=SUPER,q,killclient
      bind=SUPER,f,togglefullscreen
      bind=SUPER,o,toggleoverview
      bind=SUPER,Left,focusdir,left
      bind=SUPER,Right,focusdir,right
      bind=SUPER,Up,focusdir,up
      bind=SUPER,Down,focusdir,down

      bind=SUPER,1,view,1
      bind=SUPER,2,view,2
      bind=SUPER,3,view,3
      bind=SUPER,4,view,4
      bind=SUPER+SHIFT,1,tag,1
      bind=SUPER+SHIFT,2,tag,2
      bind=SUPER+SHIFT,3,tag,3
      bind=SUPER+SHIFT,4,tag,4
      bind=SUPER+CTRL,r,reload_config
      bind=SUPER+SHIFT,q,quit
    '';
  };
}
