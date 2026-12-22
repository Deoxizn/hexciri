# Hexciri ships no zram at all by default: the fork never copies upstream's
# zram-generator conf (default/systemd/zram-generator.conf.d/ is not a
# copy_subset) and EndeavourOS does not install zram-generator, so there is no
# swap device for patch 62's oomd assumptions to lean on.
#
# <=16 GiB: size zram to full RAM with zstd (~3:1 on desktop/browser pages)
# without a zram-resident-limit (hitting mem_limit returns -ENOMEM on an
# already-assigned zram slot without overflowing to disk swap or tripping
# oomd's swap limit), and raise vm.swappiness to 100 so cold app.slice pages
# compress into zram while session.slice stays pinned in RAM (patch 62).
#
# <=8 GiB: the desktop's 1G MemoryMin floors are sized for 8 GiB, so scale
# them to 12.5% of RAM.
#
# >16 GiB: keep the default swap profile and scale kswapd's watermark
# inversely with RAM, so 32-128 GiB machines hold a ~200-400 MiB runway
# instead of reserving gigabytes.
meminfo=${HEXCIRI_MEMINFO:-/proc/meminfo}
sysctl_dir=${HEXCIRI_SYSCTL_DIR:-/etc/sysctl.d}
zram_dir=${HEXCIRI_ZRAM_DIR:-/etc/systemd/zram-generator.conf.d}
systemd_dir=${HEXCIRI_SYSTEMD_DIR:-/etc/systemd}
zram_generator=${HEXCIRI_ZRAM_GENERATOR:-/usr/lib/systemd/zram-generator}
# 9 GiB catches 8 GiB machines (whose MemTotal reads ~7.3-7.9 GiB);
# 17 GiB catches 12 and 16 GiB machines; 32 and 68 GiB pick the watermark.
low_memory_kib=9437184
zram_profile_kib=17825792
watermark_mid_kib=35651584
watermark_high_kib=71303168

write_atomic() {
  local dest=$1 tmp
  tmp=$(mktemp "$(dirname "$dest")/.$(basename "$dest").XXXXXX") || return 1
  if cat >"$tmp" && chmod 0644 "$tmp" && mv -f "$tmp" "$dest"; then
    return 0
  fi
  rm -f "$tmp"
  return 1
}

total_kib=$(awk '$1 == "MemTotal:" { print $2; exit }' "$meminfo" 2>/dev/null)
if [[ ! $total_kib =~ ^[0-9]+$ ]] || (( total_kib == 0 )); then
  return 0 2>/dev/null || exit 0
fi

# A firmware graphics aperture is taken from RAM before Linux starts, so it is
# invisible to MemTotal and unreclaimable. Warn when it is a real share.
_gpu_reserved=$("$(dirname "$0")/../../bin/hexciri-hw-gpu-reserved" 2>/dev/null || true)
if [[ $_gpu_reserved =~ ^[0-9]+$ ]] && (( _gpu_reserved >= 512 && _gpu_reserved * 1024 >= total_kib / 8 )); then
  echo "Warning: firmware reserves ${_gpu_reserved} MiB for integrated graphics out of $(( total_kib / 1024 )) MiB RAM. Lower the iGPU/UMA memory in the BIOS if you need that RAM." >&2
fi
unset _gpu_reserved

if (( total_kib <= zram_profile_kib )); then
  # Without the generator the zram conf is inert and swappiness=100 would
  # push cold pages to disk swap instead of RAM zram, so write nothing.
  if [[ ! -x $zram_generator && ! -f $zram_generator ]]; then
    echo "Warning: systemd-zram-generator not installed, low-memory zram + swappiness skipped (sudo pacman -S zram-generator)" >&2
  else
    mkdir -p "$zram_dir" "$sysctl_dir"

    # Named to sort after the default 90-*.conf zram and 99-*-sysctl.conf files.
    write_atomic "$zram_dir/95-hexciri-low-memory.conf" <<'CONF'
# <=16 GiB machines: full-RAM zstd zram; see install/hardware/low-memory.sh.
[zram0]
zram-size = ram
compression-algorithm = zstd
CONF

    write_atomic "$sysctl_dir/zz-hexciri-low-memory.conf" <<'CONF'
# <=16 GiB machines: compress cold app.slice pages to RAM-backed zram instead of
# evicting executable page cache to disk (session.slice has MemorySwapMax=0);
# see install/hardware/low-memory.sh.
vm.swappiness=100
CONF

    # An image's first boot runs this after systemd-sysctl and zram-generator
    # have already run, and its migration is already marked done, so apply now.
    if [[ ${HEXCIRI_IMAGE_DEFERRED_HARDWARE:-} == "1" ]]; then
      sysctl -q -p "$sysctl_dir/zz-hexciri-low-memory.conf" ||
        echo "Warning: could not apply low-memory sysctl override" >&2
      if systemctl daemon-reload; then
        zram_used=$(awk '$1 == "/dev/zram0" { print $4; exit }' /proc/swaps 2>/dev/null)
        if [[ ${zram_used:-0} == "0" ]]; then
          systemctl restart dev-zram0.swap ||
            echo "Warning: could not restart dev-zram0.swap; new zram sizing applies on next boot" >&2
        fi
      else
        echo "Warning: systemctl daemon-reload failed; new zram sizing applies on next boot" >&2
      fi
    fi
  fi
else
  rm -f "$zram_dir/95-hexciri-low-memory.conf" "$sysctl_dir/zz-hexciri-low-memory.conf"
fi

if (( total_kib <= low_memory_kib )); then
  # The desktop's MemoryMin=1G floors are sized for 8 GiB. On less, 1G shields
  # most or all of RAM from reclaim and the kernel OOM-kills the session itself,
  # so the floors become an eighth of RAM, which is 1G at 8 GiB (#23174).
  for unit in user.slice user-.slice user@.service session.slice; do
    case $unit in
      session.slice) dir=$systemd_dir/user/$unit.d section=Slice ;;
      *.service) dir=$systemd_dir/system/$unit.d section=Service ;;
      *) dir=$systemd_dir/system/$unit.d section=Slice ;;
    esac
    mkdir -p "$dir"
    printf '# <=8 GiB machines: see install/hardware/low-memory.sh.\n[%s]\nMemoryMin=12.5%%\n' "$section" |
      write_atomic "$dir/zz-hexciri-low-memory.conf"
  done
else
  rm -f "$systemd_dir"/system/{user.slice,user-.slice,user@.service}.d/zz-hexciri-low-memory.conf \
    "$systemd_dir/user/session.slice.d/zz-hexciri-low-memory.conf"
fi

# >16 GiB: scale the kswapd watermark inversely with RAM so the reserve stays
# ~200-400 MiB instead of 1.6-3.2 GiB on 64-128 GiB hosts (#23331).
if (( total_kib > zram_profile_kib )); then
  if (( total_kib <= watermark_mid_kib )); then
    watermark_scale=50
  elif (( total_kib <= watermark_high_kib )); then
    watermark_scale=25
  else
    watermark_scale=10
  fi
  mkdir -p "$sysctl_dir"
  write_atomic "$sysctl_dir/99-hexciri-watermark.conf" <<CONF
# >16 GiB machines: kswapd free-memory watermark scaled inversely with RAM
# (~200-400 MiB runway); see install/hardware/low-memory.sh.
vm.watermark_scale_factor=$watermark_scale
CONF
else
  rm -f "$sysctl_dir/99-hexciri-watermark.conf"
fi
