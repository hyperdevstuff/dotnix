{ pkgs, username, ... }:

let
  # Sekiro is hard-capped at 60 FPS, so the P-cores never need to boost to
  # 4.4 GHz. Measurements on this LOQ at 3.6 GHz still showed 85-97 °C in
  # gameplay, so the gaming profile is 3.2 GHz + a sane package power cap.
  # Tune from the command line without rebuilding:
  #   sudo cpu-cap game 3000 2400 35 50   # P MHz, E MHz, PL1 W, PL2 W
  cpuCap = pkgs.writeShellApplication {
    name = "cpu-cap";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnused
      pkgs.util-linux
    ];
    text = ''
      # Cap CPU frequency and package power while gaming, then restore the
      # firmware values on exit. P-cores (0-7 on this i5-12450HX) get one
      # frequency limit, E-cores (8-11) another. Limits are applied per
      # cpufreq policy because intel_pstate exposes one policy per logical
      # CPU here.
      state_file=/run/cpu-cap.state
      declare -A rapl_dirs=(
        [rapl]=/sys/class/powercap/intel-rapl:0
        [rapl_mmio]=/sys/class/powercap/intel-rapl-mmio:0
      )
      rapl_keys=(rapl rapl_mmio)
      shopt -s nullglob
      p_max=''${CPU_CAP_P_MAX:-3200000}
      e_max=''${CPU_CAP_E_MAX:-2600000}
      pl1=''${CPU_CAP_PL1:-45000000}
      pl2=''${CPU_CAP_PL2:-65000000}

      cmd=''${1:-game}
      shift || true

      read_limit() {
        local value=$1 scale=1
        if [[ -n $2 ]]; then value=$2; scale=$3; fi
        if [[ ! $value =~ ^[1-9][0-9]{0,8}$ ]]; then
          echo "cpu-cap: invalid limit: $value" >&2
          return 2
        fi
        echo "$((value * scale))"
      }

      state_get() {
        sed -n "s/^$1=//p" "$state_file"
      }

      lock_state() {
        umask 077
        exec 9>"$state_file.lock"
        flock -x -w 3 9
      }

      expand_cpu_list() {
        local spec=$1 part a b i
        local -a out=() parts
        IFS=',' read -r -a parts <<< "$spec"
        for part in "''${parts[@]}"; do
          if [[ $part == *-* ]]; then
            a=''${part%%-*}
            b=''${part##*-}
            for ((i = a; i <= b; i++)); do out+=("$i"); done
          else
            out+=("$part")
          fi
        done
        printf '%s ' "''${out[@]}"
      }

      p_cpus=" $(expand_cpu_list "$(cat /sys/devices/cpu_core/cpus 2>/dev/null || echo 0-7)")"

      policy_target() {
        local policy=$1 cpu is_p=0
        local -a policy_cpus
        read -r -a policy_cpus <<< "$(cat "$policy/affected_cpus")"
        for cpu in "''${policy_cpus[@]}"; do
          if [[ $p_cpus == *" $cpu "* ]]; then is_p=1; fi
        done
        if (( is_p )); then echo "$p_max"; else echo "$e_max"; fi
      }

      write_limit() {
        local target=$1 value=$2
        if ! printf '%s\n' "$value" > "$target"; then
          printf 'cpu-cap: could not write %s to %s\n' "$value" "$target" >&2
          return 1
        fi
      }

      save_state() (
        temp=$(mktemp "$state_file.XXXXXX")
        trap 'rm -f -- "$temp"' EXIT
        if [[ -f $state_file ]]; then
          cat "$state_file" > "$temp"
        else
          for policy in /sys/devices/system/cpu/cpufreq/policy*; do
            original=$(cat "$policy/scaling_max_freq")
            printf '%s=%s\n' "''${policy##*/}" "$original" >> "$temp"
          done
        fi
        for key in "''${rapl_keys[@]}"; do
          dir="''${rapl_dirs[$key]}"
          if [[ -z $(sed -n "s/^''${key}_pl1=//p" "$temp") &&
                -r $dir/constraint_0_power_limit_uw && -r $dir/constraint_1_power_limit_uw ]]; then
            original2=$(cat "$dir/constraint_1_power_limit_uw")
            original1=$(cat "$dir/constraint_0_power_limit_uw")
            printf '%s_pl2=%s\n%s_pl1=%s\n' "$key" "$original2" "$key" "$original1" >> "$temp"
          fi
        done
        mv -f -- "$temp" "$state_file"
      )

      case $cmd in
        game)
          p_max=$(read_limit "$p_max" "''${1:-}" 1000)
          e_max=$(read_limit "$e_max" "''${2:-}" 1000)
          pl1=$(read_limit "$pl1" "''${3:-}" 1000000)
          pl2=$(read_limit "$pl2" "''${4:-}" 1000000)

          lock_state
          save_state
          result=0
          for policy in /sys/devices/system/cpu/cpufreq/policy*; do
            target=$(policy_target "$policy")
            original=$(state_get "''${policy##*/}")
            [[ -n $original ]] || continue
            if (( target > original )); then target=$original; fi
            write_limit "$policy/scaling_max_freq" "$target" || result=1
          done

          for key in "''${rapl_keys[@]}"; do
            dir="''${rapl_dirs[$key]}"
            orig_pl1=$(state_get "''${key}_pl1")
            orig_pl2=$(state_get "''${key}_pl2")
            [[ -n $orig_pl1 && -n $orig_pl2 ]] || continue
            target2=$((pl2 < orig_pl2 ? pl2 : orig_pl2))
            target1=$((pl1 < orig_pl1 ? pl1 : orig_pl1))
            if (( target1 > target2 )); then target1=$target2; fi
            write_limit "$dir/constraint_1_power_limit_uw" "$target2" || result=1
            write_limit "$dir/constraint_0_power_limit_uw" "$target1" || result=1
          done

          if (( result == 0 )); then
            echo "cpu-cap: P-cores <= $((p_max / 1000)) MHz, E-cores <= $((e_max / 1000)) MHz, PL1 <= $((pl1 / 1000000)) W, PL2 <= $((pl2 / 1000000)) W"
          fi
          exit "$result"
          ;;
        reset)
          lock_state
          if [[ -f $state_file ]]; then
            result=0
            while IFS='=' read -r name value; do
              case $name in
                rapl_pl2) path="''${rapl_dirs[rapl]}/constraint_1_power_limit_uw" ;;
                rapl_pl1) path="''${rapl_dirs[rapl]}/constraint_0_power_limit_uw" ;;
                rapl_mmio_pl2) path="''${rapl_dirs[rapl_mmio]}/constraint_1_power_limit_uw" ;;
                rapl_mmio_pl1) path="''${rapl_dirs[rapl_mmio]}/constraint_0_power_limit_uw" ;;
                policy*)
                  path="/sys/devices/system/cpu/cpufreq/$name/scaling_max_freq"
                  ;;
                *) continue ;;
              esac
              # sysfs attributes can disappear when a policy or driver is offline.
              if [[ ! -e $path ]]; then
                echo "cpu-cap: $path unavailable during reset" >&2
                result=1
                continue
              fi
              write_limit "$path" "$value" || result=1
            done < "$state_file"
            if (( result != 0 )); then exit "$result"; fi
            rm -f "$state_file"
            echo "cpu-cap: restored stock CPU limits"
          fi
          ;;
        status)
          for policy in /sys/devices/system/cpu/cpufreq/policy*; do
            printf '%-10s max=%-8s now=%s\n' "$(basename "$policy")" \
              "$(cat "$policy/scaling_max_freq")" \
              "$(cat "$policy/scaling_cur_freq" 2>/dev/null || echo n/a)"
          done
          for key in "''${rapl_keys[@]}"; do
            dir="''${rapl_dirs[$key]}"
            [[ -d $dir ]] || continue
            if [[ -r $dir/constraint_0_power_limit_uw && -r $dir/constraint_1_power_limit_uw ]]; then
              printf '%s: PL1=%s W  PL2=%s W\n' "''${dir##*/}" \
                "$(( $(cat "$dir/constraint_0_power_limit_uw") / 1000000 ))" \
                "$(( $(cat "$dir/constraint_1_power_limit_uw") / 1000000 ))"
            else
              printf '%s: run with sudo to read PL1/PL2\n' "''${dir##*/}"
            fi
          done
          ;;
        *)
          echo "usage: cpu-cap [game [p_mhz e_mhz pl1_w pl2_w] | reset | status]" >&2
          exit 2
          ;;
      esac
    '';
  };
in
{
  environment.systemPackages = [ cpuCap ];

  # GameMode starts the cap for its first client and resets it after its last
  # client exits. NOPASSWD is scoped to this one helper.
  security.sudo.extraRules = [
    {
      users = [ username ];
      commands = [
        {
          command = "${cpuCap}/bin/cpu-cap";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  # gamemoded's PATH does not include /run/current-system/sw/bin (it is just
  # the pkexec wrapper), and /run/current-system/sw/bin/sudo is not setuid,
  # so the hook must call the setuid wrapper by absolute path.
  programs.gamemode.settings.custom = {
    start = "/run/wrappers/bin/sudo -n ${cpuCap}/bin/cpu-cap game";
    end = "/run/wrappers/bin/sudo -n ${cpuCap}/bin/cpu-cap reset";
  };

  # Gamescope gives the game its own nested Xwayland session, so Wine owns
  # the cursor inside it instead of racing niri's cursor through
  # xwayland-satellite (that race is what showed a Bibata cursor and Wine's
  # cursor at the same time in Sekiro's menus). It also pins the game to a
  # fixed 1920x1080@60 output, which keeps VRR/fractional scaling out of the
  # picture. Lutris launches it when the per-game "Enable Gamescope" option
  # is set (see sekiro-shadows-die-twice-local.yml).
  #
  # Deliberately no capSysNice: Lutris runs inside bubblewrap with
  # no_new_privs, so a capability wrapper is stripped at exec and gamescope
  # dies with "failed to inherit capabilities: Operation not permitted".
  # Gamescope runs fine without realtime priority.
  programs.gamescope.enable = true;

  # Optional: a sched_ext scheduler that understands Intel P/E cores. It
  # improves 1% lows and frame pacing on hybrid CPUs. Uncomment, rebuild,
  # and keep whichever of scx_lavd / scx_bpfland feels smoother:
  #
  # services.scx-loader = {
  #   enable = true;
  #   config.default_sched = "scx_lavd";
  # };
}
