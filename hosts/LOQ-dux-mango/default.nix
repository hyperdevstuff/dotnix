{
  config,
  inputs,
  lib,
  pkgs,
  username,
  ...
}:

let
  systemctl = "${pkgs.systemd}/bin/systemctl";
  mango = lib.getExe config.programs.mango.package;
  mmsg = "${config.programs.mango.package}/bin/mmsg";

  mirrorOutput = pkgs.writeShellScript "mango-mirror-output" ''
    output=$(${mmsg} get all-monitors | ${lib.getExe pkgs.jq} -er '.monitors[] | select(.active) | .name') || exit 1
    exec ${lib.getExe pkgs.wl-mirror} "$output"
  '';

  powerOffOutputs = pkgs.writeShellScript "mango-power-off-outputs" ''
    ${mmsg} get all-monitors | ${lib.getExe pkgs.jq} -r '.monitors[].name' | while IFS= read -r output; do
      ${mmsg} dispatch "sleep_monitor,$output"
    done
  '';

  dotnixBinds = pkgs.replaceVars ../../dotfiles/mango/binds.conf {
    mirrorOutput = toString mirrorOutput;
    powerOffOutputs = toString powerOffOutputs;
  };

  startSession = pkgs.writeShellScript "start-mango-session" ''
    set -e
    ${pkgs.dbus}/bin/dbus-update-activation-environment --systemd --all
    exec ${systemctl} --user start mango-session.target
  '';

  session = pkgs.writeShellScript "mango-session" ''
    export XDG_CURRENT_DESKTOP=mango XDG_SESSION_DESKTOP=mango XDG_SESSION_TYPE=wayland
    # Keep Chromium/Electron on the Wayland backend so fractional scaling is
    # handled by the compositor instead of XWayland's blurry upscale.
    export NIXOS_OZONE_WL=1
    export ELECTRON_OZONE_PLATFORM_HINT=auto
    export MOZ_ENABLE_WAYLAND=1

    # Refresh the Dotnix extras against DMS's live bindings before Mango reads
    # them. This also covers the first login, where Mango can start before the
    # Home Manager activation has generated the file.
    config_dir="''${XDG_CONFIG_HOME:-$HOME/.config}/mango"
    if [ -f "$config_dir/dms/binds.conf" ]; then
      ${filterBinds} "$config_dir/dms/binds.conf" > "$config_dir/dotnix-binds.conf.tmp" \
        && mv -f "$config_dir/dotnix-binds.conf.tmp" "$config_dir/dotnix-binds.conf" \
        || rm -f "$config_dir/dotnix-binds.conf.tmp"
    fi

    trap '${systemctl} --user stop mango-session.target' EXIT
    ${mango}
  '';

  duxMangoDefaults = pkgs.runCommand "dux-mango-defaults" {
    nativeBuildInputs = [ config.programs.dux-shell.package ];
  } (builtins.readFile ../../dotfiles/mango/prepare-dux-defaults.sh);

  # One-time migration for the old activation hook that merged a generated port
  # block into DMS's binds.conf.
  stripLegacyBinds = pkgs.writeShellScript "strip-legacy-mango-binds" ''
    exec ${lib.getExe pkgs.gawk} -f ${../../dotfiles/mango/strip-legacy-binds.awk} ${dotnixBinds} "$1"
  '';

  # DMS's keymap predates Mango 0.19: its stock SUPER+Tab still cycles the
  # focus stack. Replace only those exact lines, so a key the user changed in
  # DMS settings is left untouched.
  migrateOverviewBinds = pkgs.writeShellScript "migrate-mango-overview-binds" ''
    exec ${lib.getExe pkgs.gawk} -f ${../../dotfiles/mango/migrate-overview-binds.awk} "$1"
  '';

  # The extras file is generated next to DMS's file so it can exclude keys the
  # live DMS config already binds.
  filterBinds = pkgs.writeShellScript "filter-dotnix-mango-binds" ''
    exec ${lib.getExe pkgs.gawk} -f ${../../dotfiles/mango/filter-dux-binds.awk} ${dotnixBinds} "$1"
  '';

  mangoConfig = pkgs.replaceVarsWith {
    src = ../../dotfiles/mango/config.conf;
    replacements.startSession = toString startSession;
    postCheck = ''
      fixture=$(mktemp -d)
      ln -s "$target" "$fixture/config.conf"
      ln -s ${duxMangoDefaults} "$fixture/dms"
      # Exercise the same filter the activation hook runs, so a key the DMS
      # defaults already bind cannot reach the compositor as a conflict.
      ${filterBinds} ${duxMangoDefaults}/binds.conf > "$fixture/dotnix-binds.conf"
      ${mango} -c "$fixture/config.conf" -p > "$fixture/diagnostics" 2>&1
      if [ -s "$fixture/diagnostics" ]; then
        cat "$fixture/diagnostics"
        exit 1
      fi
    '';
  };
in
{
  imports = [ ../LOQ ];

  system.nixos.tags = [ "LOQ-dux-mango" ];
  programs.mango.enable = true;
  programs.mango.package = inputs.nixpkgs-mango.legacyPackages.${pkgs.stdenv.hostPlatform.system}.mango;
  programs.dux-shell.enable = true;

  services.greetd.settings.default_session.command =
    lib.mkForce "${pkgs.tuigreet}/bin/tuigreet --time --asterisks --remember --cmd ${session}";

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

  home-manager.users.${username} =
    { config, lib, ... }:
    let
      duxMangoDir = lib.escapeShellArg "${config.xdg.configHome}/mango/dms";
      duxBinds = lib.escapeShellArg "${config.xdg.configHome}/mango/dotnix-binds.conf";
    in
    {
      # DMS owns ./dms/binds.conf. Dotnix extras live in a separate file that
      # config.conf sources after DMS, so a key changed in DMS settings always
      # wins. The extras file is regenerated here and omits any key the live DMS
      # file already binds.
      home.activation.duxMango = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        for file in binds.conf colors.conf; do
          destination=${duxMangoDir}/"$file"
          if [[ ! -e "$destination" && ! -L "$destination" ]]; then
            run install -Dm644 "${duxMangoDefaults}/$file" "$destination"
          fi
        done

        binds=${duxMangoDir}/binds.conf
        if [[ -f "$binds" && ! -L "$binds" ]] && grep -qxF '# Dotnix Mango keybinding port' "$binds"; then
          if [[ ! -v DRY_RUN ]]; then
            staged=$(mktemp "$binds.XXXXXX")
            if ${stripLegacyBinds} "$binds" > "$staged"; then
              chmod --reference="$binds" "$staged"
              mv -T "$staged" "$binds"
            else
              rm -f "$staged"
              exit 1
            fi
          fi
        fi

        if [[ -f "$binds" && ! -L "$binds" && ! -v DRY_RUN ]]; then
          staged=$(mktemp "$binds.XXXXXX")
          if ${migrateOverviewBinds} "$binds" > "$staged"; then
            if cmp -s "$binds" "$staged"; then
              rm -f "$staged"
            else
              chmod --reference="$binds" "$staged"
              mv -T "$staged" "$binds"
            fi
          else
            rm -f "$staged"
            exit 1
          fi
        fi

        staged=$(mktemp)
        dms_binds=${duxMangoDir}/binds.conf
        [[ -f "$dms_binds" ]] || dms_binds=/dev/null
        if ${filterBinds} "$dms_binds" > "$staged"; then
          run install -Dm644 "$staged" ${duxBinds}
        else
          rm -f "$staged"
          exit 1
        fi
        rm -f "$staged"
      '';

      xdg.configFile."mango/config.conf".source = mangoConfig;
    };
}
