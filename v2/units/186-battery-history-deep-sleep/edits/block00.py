import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-battery-status"

# Upstream PR #22209 (0b21a490f): battery history shows Deep sleep wattage
# and a Stand-by estimate; usage history persists on 1%/5-min intervals;
# battery-status falls back to persistent sleep-history.tsv after reboot.
# sleep_state_dir sits BEFORE shell_output=false (upstream: after
# sleep_run_dir) so unit 55's sleep-dirs new-text stays contiguous and
# 55 stays replayable. The sleep-history.tsv column order below matches
# the fork's own hexciri-sleep-stats writer (unit 55 files/).

OLD_0 = r"""
shell_output=false
"""

NEW_0 = r"""
sleep_state_dir="${HEXCIRI_SLEEP_STATE_DIR:-/var/lib/hexciri}"
shell_output=false
"""

OLD_1 = r"""  # Last sleep drain telemetry written by /usr/lib/systemd/system-sleep/hexciri-sleep-stats.
  last_sleep_file="$sleep_run_dir/last-sleep"
  if [[ -r $last_sleep_file ]]; then
    s_mode="" s_dur="" s_ac="0" s_dpct="" s_pct_hr="" s_w="" s_s0ix=""
    while IFS=$'\t' read -r key val; do
      case "$key" in
        mode) s_mode=$val ;;
        duration_s) s_dur=$val ;;
        ac_plugged) s_ac=$val ;;
        delta_pct) s_dpct=$val ;;
        drain_pct_hr) s_pct_hr=$val ;;
        drain_w) s_w=$val ;;
        s0ix_pct) s_s0ix=$val ;;
      esac
    done <"$last_sleep_file"

    if [[ $s_ac == "0" && $s_dur =~ ^[0-9]+$ ]] && (( s_dur >= 300 )); then
      s_minutes=$(( (s_dur + 30) / 60 ))
      s_formatted=$(format_duration "$s_minutes")
      if [[ -n $s_formatted ]]; then
        printf 'sleep_duration\t%s\n' "$s_formatted"
        [[ -n $s_dpct ]] && printf 'sleep_drain_pct\t%s%%\n' "$s_dpct"
        [[ -n $s_pct_hr ]] && printf 'sleep_drain_pct_hr\t%s%%/h\n' "$s_pct_hr"
        [[ -n $s_w ]] && printf 'sleep_drain_w\t%sW\n' "$s_w"
        [[ -n $s_s0ix ]] && printf 'sleep_s0ix\t%s%%\n' "$s_s0ix"
        [[ -n $s_mode ]] && printf 'sleep_mode\t%s\n' "$s_mode"
      fi
    fi
  fi
"""

NEW_1 = r"""  # Last sleep drain telemetry written by /usr/lib/systemd/system-sleep/hexciri-sleep-stats.
  # Fall back to the persistent history (within 7 days) after a reboot clears /run/hexciri/last-sleep.
  last_sleep_file="$sleep_run_dir/last-sleep"
  sleep_history_file="$sleep_state_dir/sleep-history.tsv"
  s_mode="" s_dur="" s_ac="0" s_dpct="" s_pct_hr="" s_w="" s_s0ix=""
  read_sleep_fields() {
    while IFS=$'\t' read -r key val; do
      case "$key" in
        mode) s_mode=$val ;;
        duration_s) s_dur=$val ;;
        ac_plugged) s_ac=$val ;;
        delta_pct) s_dpct=$val ;;
        drain_pct_hr) s_pct_hr=$val ;;
        drain_w) s_w=$val ;;
        s0ix_pct) s_s0ix=$val ;;
      esac
    done
  }
  if [[ -r $last_sleep_file ]]; then
    read_sleep_fields <"$last_sleep_file"
  elif [[ -r $sleep_history_file ]]; then
    # Column order from default/systemd/system-sleep/hexciri-sleep-stats:
    # 1:timestamp 2:mode 3:duration_s 4:ac_plugged 5:delta_pct 6:delta_wh 7:drain_pct_hr 8:drain_w 9:s0ix_pct
    history_cutoff=$(( $(date +%s) - 7 * 86400 ))
    read_sleep_fields < <(awk -F'\t' -v cutoff="$history_cutoff" 'NF >= 4 && $1 ~ /^[0-9]+$/ { line = $0 } END {
      if (line == "") exit
      split(line, f, "\t")
      if (f[1] + 0 < cutoff) exit
      printf "mode\t%s\nduration_s\t%s\nac_plugged\t%s\ndelta_pct\t%s\ndrain_pct_hr\t%s\ndrain_w\t%s\ns0ix_pct\t%s\n",
        f[2], f[3], f[4], f[5], f[7], f[8], f[9]
    }' "$sleep_history_file")
  fi

  if [[ $s_ac == "0" && $s_dur =~ ^[0-9]+$ ]] && (( s_dur >= 300 )); then
    s_minutes=$(( (s_dur + 30) / 60 ))
    s_formatted=$(format_duration "$s_minutes")
    if [[ -n $s_formatted ]]; then
      printf 'sleep_duration\t%s\n' "$s_formatted"
      [[ -n $s_dpct ]] && printf 'sleep_drain_pct\t%s%%\n' "$s_dpct"
      [[ -n $s_pct_hr ]] && printf 'sleep_drain_pct_hr\t%s%%/h\n' "$s_pct_hr"
      [[ -n $s_w ]] && printf 'sleep_drain_w\t%sW\n' "$s_w"
      [[ -n $s_s0ix ]] && printf 'sleep_s0ix\t%s%%\n' "$s_s0ix"
      [[ -n $s_mode ]] && printf 'sleep_mode\t%s\n' "$s_mode"

      # Sum remaining energy across all present system batteries (matching
      # hexciri-sleep-stats) so dual-battery laptops don't under-report standby.
      # Use the sysfs sum only when every present system battery contributed.
      sysfs_energy_uwh=0
      sysfs_present_count=0
      sysfs_bat_count=0
      for supply in "$power_supply_path"/*; do
        [[ -r $supply/type && $(<"$supply/type") == "Battery" ]] || continue
        if [[ -r $supply/present && $(<"$supply/present") == "0" ]]; then
          continue
        fi
        if [[ -r $supply/scope && $(<"$supply/scope") == "Device" ]]; then
          continue
        fi
        (( ++sysfs_present_count ))
        if s_e_now=$(read_sysfs_number "$supply/energy_now"); then
          sysfs_energy_uwh=$(( sysfs_energy_uwh + s_e_now ))
          (( ++sysfs_bat_count ))
        elif s_c_now=$(read_sysfs_number "$supply/charge_now"); then
          s_v_design=$(read_sysfs_number "$supply/voltage_min_design" || read_sysfs_number "$supply/voltage_now" || true)
          if [[ -n ${s_v_design:-} ]] && (( s_v_design > 0 )); then
            sysfs_energy_uwh=$(( sysfs_energy_uwh + (s_c_now * s_v_design) / 1000000 ))
            (( ++sysfs_bat_count ))
          fi
        fi
      done

      s_standby_h=$(awk \
        -v sysfs_uwh="$sysfs_energy_uwh" -v sysfs_count="$sysfs_bat_count" -v sysfs_present="$sysfs_present_count" \
        -v energy="$energy" -v full="$energy_full" -v pct="$percentage" \
        -v drain_w="$s_w" -v drain_pct_hr="$s_pct_hr" 'BEGIN {
        e = (sysfs_present + 0 > 0 && sysfs_count + 0 == sysfs_present + 0 && sysfs_uwh + 0 > 0) ? (sysfs_uwh / 1000000) : (energy + 0)
        if (e <= 0 && full + 0 > 0 && pct + 0 > 0) e = full * pct / 100
        if (e > 0 && drain_w + 0 > 0) {
          printf "%.1f", e / drain_w
        } else if (pct + 0 > 0 && drain_pct_hr + 0 > 0) {
          printf "%.1f", pct / drain_pct_hr
        }
      }')
      [[ -n $s_standby_h ]] && printf 'sleep_standby_hours\t%s\n' "$s_standby_h"
    fi
  fi
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".battery-history.186.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

# (old, new, label); file order top-to-bottom, applied bottom-to-top so no
# replacement disturbs a later anchor. A new=="" pair is a deletion: done
# when the old text is already gone.
pairs = [
    (OLD_0, NEW_0, 'sleep state dir (before shell_output=false, keeps 55 replayable)'),
    (OLD_1, NEW_1, 'last sleep: read_sleep_fields + sleep-history.tsv fallback + standby estimate'),

]
applied = 0
out = raw
for old, new, label in reversed(pairs):
    if new == "":
        if old not in out:
            print("%s %s: already present, skipping" % (target, label))
            continue
    elif new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1 (%s)" % (target, out.count(new), label))
        print("%s %s: already present, skipping" % (target, label))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (target, out.count(old), label))
    out = out.replace(old, new, 1)
    applied += 1
    print("patched: %s %s" % (target, label))

if applied:
    _atomic_write(target, out)
    for _m, _want in (
        ('sleep_state_dir=', 1),
        ('sleep_history_file="$sleep_state_dir/sleep-history.tsv"', 1),
        ('read_sleep_fields() {', 1),
        ('sleep-history.tsv', 1),
        ('sleep_standby_hours', 1),
        ('s_standby_h=$(awk', 1),
    ):
        if out.count(_m) != _want:
            _die(target + ": validation marker %r occurs %d times after edit, want exactly %d" % (_m, out.count(_m), _want))

