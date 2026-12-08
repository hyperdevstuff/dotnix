{
  config,
  pkgs,
  lib,
  ...
}:

let
  defaultRecordDir = "${config.xdg.userDirs.videos}/gameplays";
in
{
  # Toggle a video-only recording of the focused output. wl-screenrec uses the
  # GPU encoder when available; no --audio flag, so no microphone or desktop
  # audio is captured. The state files live in XDG_RUNTIME_DIR so a second
  # press stops the same process and the recording is finalized cleanly.
  home.packages = [
    (pkgs.writeShellApplication {
      name = "game-record";
      runtimeInputs = with pkgs; [
        coreutils
        jq
        libnotify
        wl-screenrec
      ];
      text = ''
        runtime_dir="''${XDG_RUNTIME_DIR:-/tmp}"
        state_dir="$runtime_dir/game-record"
        pid_file="$state_dir/pid"
        path_file="$state_dir/path"
        log_file="$state_dir/log"
        mkdir -p "$state_dir"

        notify() {
          notify-send -a "Game Recorder" -i media-record "$@" || true
        }

        running_pid() {
          [[ -f "$pid_file" ]] || return 1
          local pid
          pid=$(cat "$pid_file" 2>/dev/null) || return 1
          kill -0 "$pid" 2>/dev/null || return 1
          printf '%s' "$pid"
        }

        if pid=$(running_pid); then
          path=$(cat "$path_file" 2>/dev/null || true)
          kill -INT "$pid" 2>/dev/null || true
          for _ in $(seq 1 100); do
            kill -0 "$pid" 2>/dev/null || break
            sleep 0.1
          done
          if kill -0 "$pid" 2>/dev/null; then
            kill -TERM "$pid" 2>/dev/null || true
          fi
          rm -f "$pid_file" "$path_file"
          if [[ -n "$path" && -s "$path" ]]; then
            notify "Recording saved" "$(basename "$path") ($(du -h "$path" | cut -f1))"
          else
            notify "Recording failed" "No video was written"
          fi
          exit 0
        fi

        rm -f "$pid_file" "$path_file"

        if [[ -n "''${GAME_RECORD_DIR:-}" ]]; then
          record_dir=$GAME_RECORD_DIR
        else
          record_dir=${lib.escapeShellArg defaultRecordDir}
        fi
        mkdir -p "$record_dir"
        path="$record_dir/gameplay_$(date +%Y-%m-%d_%H-%M-%S).mp4"

        # Follow the focused monitor so a fullscreen game on either display is
        # captured. Both Mango and niri are supported; a single-monitor setup
        # needs no explicit output.
        output=""
        if command -v mmsg >/dev/null 2>&1; then
          output=$(mmsg get all-monitors 2>/dev/null \
            | jq -er '.monitors[] | select(.active) | .name' 2>/dev/null \
            | head -n1) || output=""
        fi
        if [[ -z "$output" ]] && command -v niri >/dev/null 2>&1; then
          output=$(niri msg --json focused-output 2>/dev/null \
            | jq -er '.name' 2>/dev/null) || output=""
        fi

        args=(--filename "$path")
        [[ -n "$output" ]] && args+=(--output "$output")

        wl-screenrec "''${args[@]}" >"$log_file" 2>&1 &
        pid=$!
        sleep 0.5
        if ! kill -0 "$pid" 2>/dev/null; then
          notify "Recording failed" "$(tail -n1 "$log_file" 2>/dev/null)"
          rm -f "$path"
          exit 1
        fi

        printf '%s' "$pid" >"$pid_file"
        printf '%s' "$path" >"$path_file"
        notify "Recording started" "$(basename "$path")"
      '';
    })
  ];
}
