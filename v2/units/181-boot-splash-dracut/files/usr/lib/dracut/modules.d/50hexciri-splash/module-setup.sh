#!/bin/bash
# Hexciri boot splash dracut module (50hexciri-splash).
#
# Remake of Omarchy 4.6's mkinitcpio splash hook for dracut
# (EndeavourOS). Builds sway, seatd and Quickshell into the initramfs so
# the boot splash draws the Hexciri logo, the drive-unlock prompt and the
# progress bar, in the theme's colors, in place of Plymouth.
#
# The splash runs when `splash` is on the kernel command line (and not
# `plymouth.enable=0`): the pre-trigger hook starts the session, the
# pre-pivot hook leaves it running into the real root and writes the stop
# unit, and the emergency hook takes it down. dracut's crypt hook talks
# to /usr/bin/plymouth, which is this splash's stand-in
# (default/splash/plymouth), exactly as mkinitcpio's encrypt hook did.
# The shim intentionally shadows a real plymouth in the image: if the
# plymouth package is installed, its pre-trigger hook starts nothing
# without rd.plymouth on the command line, and its --newroot call lands
# on the shim, which accepts and ignores it.
#
# Colors are baked into the image at build time from
# /var/lib/hexciri/login/colors (written by hexciri-theme-set-splash on
# every theme change); hexciri-boot-sync-dracut rebuilds the image when
# they or any splash input changes. There is no ESP credential here:
# Hexciri boots kernel+initramfs entries, not UKIs, so systemd-stub
# never hands the initramfs one.

# called by dracut
check() {
    # Upstream's HOOKS baseline falls back to Plymouth when any of these
    # is missing; here the module is simply not built, and the boot
    # stays on the console.
    require_binaries sway seatd-launch quickshell || return 1
    return 0
}

# called by dracut
depends() {
    # KMS drivers for the displays. udev comes from dracut's base.
    echo drm
    return 0
}

# called by dracut
installkernel() {
    # The firmware framebuffer, so the splash can draw before a native
    # GPU driver binds (the session settles for it, then restarts on
    # the native driver).
    hostonly='' instmods simpledrm
    # Hot-pluggable USB pointer drivers the stock keyboard hook omits,
    # and touchpads/pointers (upstream install hook).
    hostonly='' instmods synaptics_usb
    hostonly='' instmods \
        '=drivers/hid/i2c-hid' '=drivers/hid/intel-thc-hid' \
        '=drivers/input/mouse' '=drivers/input/rmi4' \
        '=drivers/mfd/intel-lpss' '=drivers/dma/idma64' \
        '=drivers/i2c/busses/i2c-designware' '=drivers/i2c/busses/i2c-i801' \
        '=drivers/i2c/busses/i2c-piix4' '=drivers/i2c/busses/amd-mp2' \
        '=drivers/i2c/busses/qcom-geni' '=drivers/pinctrl/intel'
}

# Bulk-copy a static data directory into $initdir (upstream's
# add_omarchy_splash_dir, for dracut): dracut has no recursive-copy
# helper, so copy with cp -a after creating the target dir. A symlinked
# source is resolved to its target, and the symlink itself is recreated
# so chained relative symlinks never dangle inside the image.
hexciri_splash_dir() {
    local src=$1 real
    [[ -d $src ]] || return 0
    if [[ -L $src ]]; then
        real=$(realpath -- "$src") || return 0
        inst_dir "${src%/*}" || return 0
        ln -sf "$real" "$initdir$src" || return 0
        src=$real
    fi
    inst_dir "$src" || return 0
    cp -a -- "$src/." "$initdir$src/" || dwarn "hexciri-splash: failed to copy '$src'"
}

# Qt links ICU, whose data library is 32 MiB of collation, locale and codec
# tables the splash never reads: it runs in the C locale, and Qt draws and
# upper-cases text with its own Unicode tables. An empty data package under the
# same soname, as ICU's own stubdata builds, takes its place (#21107).
# Without gcc (base-devel) the real one comes along instead. The stub is
# installed first, so the binaries' dependency resolution finds it already
# in the image; install() copies it over the real library again at the
# end, so it wins either way. Sets HEXCIRI_SPLASH_ICU_TMP (temp dir holding
# the stub) and HEXCIRI_SPLASH_ICU_DATA (the library's real-root path).
hexciri_splash_icu_stub() {
    local data soname tmp
    data=$(ldd "$(type -P quickshell)" | awk '$1 ~ /^libicudata\.so\.[0-9]+$/ { print $3; exit }')
    [[ $data == /* ]] || return 0
    soname=${data##*/}
    tmp=$(mktemp -d) || { dwarn "hexciri-splash: no temporary directory; the image carries ICU's full data"; return 0; }
    if icupkg new "$tmp/empty.dat" &&
        genccode -q -a gcc -e "icudt${soname##*.}" -d "$tmp" "$tmp/empty.dat" &&
        gcc -shared -nostdlib -Wl,-soname,"$soname" -o "$tmp/$soname" "$tmp/empty_dat.S"; then
        inst_simple "$tmp/$soname" "$data" || dwarn "hexciri-splash: cannot install the empty $soname"
        HEXCIRI_SPLASH_ICU_TMP=$tmp
        HEXCIRI_SPLASH_ICU_DATA=$data
    else
        dwarn "hexciri-splash: cannot build an empty $soname; the image carries ICU's full data"
        rm -rf "$tmp"
    fi
}

# dracut-install's lazy resolver expands $ORIGIN against the initramfs
# path and then fails to strip the destination-root prefix when source
# and destination are the same path, so it installs to
# $initdir/$initdir/... on every hop. convert_abs_rel() builds the
# relative symlink paths in fixed-size buffers with unchecked copies,
# and the fortified __strcpy_chk aborts with "*** buffer overflow
# detected ***" (Kitten's PC, 2026-12-10: the kernel install died, no
# boot entries were written, the machine booted straight to BIOS).
# The ELFs this module installs carry $ORIGIN RUNPATHs (quickshell,
# the Qt QML plugins); rewrite those strings to the absolute /usr/lib
# they resolve to, in place in the initramfs copies, before the lazy
# resolution phase sees them. The helper (runpath-fix.py, beside this
# file) only touches DT_RPATH/DT_RUNPATH strings containing $ORIGIN,
# and only when every component resolves to /usr/lib or the file's own
# directory. A failure here warns: the build continues, but dracut
# may still abort on the $ORIGIN RUNPATHs.
hexciri_splash_fix_runpath() {
    local so
    local -a targets=()
    for so in sway seatd seatd-launch quickshell pidof killall timeout poweroff kbd_mode; do
        [[ -f $initdir/usr/bin/$so ]] && targets+=("$initdir/usr/bin/$so")
    done
    for so in "$initdir/usr/lib/qt6/plugins/platforms/libqwayland.so" \
              "$initdir/usr/lib/qt6/plugins/wayland-shell-integration/libxdg-shell.so"; do
        [[ -f $so ]] && targets+=("$so")
    done
    if [[ -d $initdir/usr/lib/qt6/qml ]]; then
        while IFS= read -r -d '' so; do
            targets+=("$so")
        done < <(find "$initdir/usr/lib/qt6/qml" -name '*.so' -print0 2>/dev/null)
    fi
    [[ -n ${HEXCIRI_SPLASH_ICU_DATA:-} && -f $initdir$HEXCIRI_SPLASH_ICU_DATA ]] && targets+=("$initdir$HEXCIRI_SPLASH_ICU_DATA")
    [[ ${#targets[@]} -gt 0 ]] || return 0
    if command -v python3 >/dev/null 2>&1; then
        python3 "$moddir/runpath-fix.py" "${targets[@]}" || dwarn "hexciri-splash: RUNPATH rewrite failed; dracut may abort on \$ORIGIN RUNPATHs"
    else
        dwarn "hexciri-splash: python3 not found; \$ORIGIN RUNPATHs stay and dracut may abort (buffer overflow)"
    fi
}

# called by dracut
install() {
    local source=/usr/share/hexciri/default/splash
    local qt=/usr/lib/qt6 module plugin file script keyboard _tmp
    local font=/usr/share/fonts/noto/NotoSansMono-Regular.ttf
    local arrow=/usr/share/icons/Adwaita/cursors/default

    # First, so the binaries' dependency resolution finds ICU's data
    # library already in the image (see hexciri_splash_icu_stub).
    hexciri_splash_icu_stub

    # Binaries (dracut resolves their libraries). A failure here warns
    # rather than failing the build: a broken splash must not leave the
    # machine without an initramfs, the boot just stays on the console
    # and crypt falls back to asking on it.
    inst_multiple sway seatd seatd-launch quickshell || dwarn "hexciri-splash: could not install sway/seatd/quickshell"
    # Tools the splash scripts use; coreutils, util-linux and sed come from base.
    inst_multiple pidof killall timeout || dwarn "hexciri-splash: could not install pidof/killall/timeout"
    if command -v poweroff >/dev/null 2>&1; then
        inst_multiple poweroff || dwarn "hexciri-splash: could not install poweroff"
    else
        dwarn "hexciri-splash: poweroff not found; the power button does nothing in the initramfs"
    fi
    if command -v kbd_mode >/dev/null 2>&1; then
        inst_multiple kbd_mode || dwarn "hexciri-splash: could not install kbd_mode"
    fi

    # What Qt and Quickshell load at run time, which no ELF dependency names.
    for plugin in platforms/libqwayland.so wayland-shell-integration/libxdg-shell.so; do
        inst_multiple "$qt/plugins/$plugin" || dwarn "hexciri-splash: could not install $qt/plugins/$plugin"
    done
    for module in QML QtQml QtQml/Models QtQml/WorkerScript QtQuick QtQuick/Shapes \
        Quickshell Quickshell/_Window Quickshell/Io Quickshell/I3 Quickshell/I3/_Ipc Quickshell/Wayland "$qt"/qml/Quickshell/Wayland/_*; do
        module=${module#"$qt/qml/"}
        for file in "$qt/qml/$module"/*; do
            if [[ ! -f $file || $file == *.qmltypes ]]; then
                continue
            elif [[ $file == *.so ]]; then
                inst_multiple "$file" || dwarn "hexciri-splash: could not install $file"
            else
                inst_simple "$file" || dwarn "hexciri-splash: could not install $file"
            fi
        done
    done

    # The keyboard the unlock prompt types with (layouts), built from
    # vconsole.conf rather than carrying it: a layout that types no Latin
    # letters comes along behind US, where the module keeps vconsole.conf
    # itself out of the image. A layouts failure leaves US defaults.
    if keyboard=$("$source/layouts" /etc/vconsole.conf 2>/dev/null); then
        _tmp=$(mktemp) || { dwarn "hexciri-splash: no temporary file for the keyboard layout"; _tmp=""; }
        if [[ -n $_tmp ]]; then
            printf '%s\n' "$keyboard" >"$_tmp"
            inst_simple "$_tmp" /usr/lib/hexciri-splash/vconsole.conf
            rm -f "$_tmp"
        fi
    else
        dwarn "hexciri-splash: cannot read the keyboard layout from /etc/vconsole.conf; the unlock prompt types US"
    fi
    # The XKB data and compose tables, as Plymouth's hook carried them for
    # its keyboard. libinput also needs input devices tagged as such, and
    # its quirks.
    hexciri_splash_dir /usr/share/X11/xkb
    hexciri_splash_dir /usr/share/X11/locale
    hexciri_splash_dir /usr/share/libinput
    inst_rules 60-input-id.rules

    # The font a shown password is drawn in (ui/Splash.qml), at its own path.
    if [[ -f $font ]]; then
        inst_simple "$font"
    else
        dwarn "hexciri-splash: $font (noto-fonts) is missing; the unlock prompt cannot show the typed password"
    fi
    # The pointer's arrow (sway.conf): the whole Adwaita cursors dir, so
    # the theme loads and the pointer scales with the output.
    if [[ -d /usr/share/icons/Adwaita/cursors ]]; then
        hexciri_splash_dir /usr/share/icons/Adwaita/cursors
        [[ -f /usr/share/icons/Adwaita/index.theme ]] && inst_simple /usr/share/icons/Adwaita/index.theme
    elif [[ -f $arrow ]]; then
        inst_simple "$arrow"
    else
        dwarn "hexciri-splash: $arrow (adwaita-cursors) is missing; the pointer is drawn unscaled"
    fi

    # The theme's colors, baked in at build time (hexciri-theme-set-splash
    # writes them on every theme change; hexciri-boot-sync-dracut rebuilds
    # when they change). Missing here, the splash falls back to its
    # defaults (SplashColors.qml).
    if [[ -f /var/lib/hexciri/login/colors ]]; then
        inst_simple /var/lib/hexciri/login/colors /usr/lib/hexciri-splash/colors
    fi
    # Custom screensaver wordmark published by hexciri-theme-set-splash-colors,
    # falling back to /usr/share/hexciri/logo.txt.
    if [[ -f /var/lib/hexciri/login/logo.txt ]]; then
        inst_simple /var/lib/hexciri/login/logo.txt /usr/lib/hexciri-splash/logo.txt
    elif [[ -f /usr/share/hexciri/logo.txt ]]; then
        inst_simple /usr/share/hexciri/logo.txt /usr/lib/hexciri-splash/logo.txt
    fi

    # The splash's own scripts and UI. The login screen shares the QML
    # (all but greeter.qml) and runs it from the real root.
    for script in answer plymouth power-button session stop ui-launch; do
        inst_simple "$source/$script" "/usr/lib/hexciri-splash/$script"
        chmod 755 "$initdir/usr/lib/hexciri-splash/$script"
    done
    # dracut's crypt hook talks to /usr/bin/plymouth; this is the stand-in.
    mkdir -p "$initdir/usr/bin"
    ln -sf /usr/lib/hexciri-splash/plymouth "$initdir/usr/bin/plymouth"
    inst_simple "$source/sway.conf" /usr/lib/hexciri-splash/sway.conf
    for file in "$source"/ui/*.qml; do
        [[ $file == */greeter.qml ]] && continue
        inst_simple "$file" "/usr/lib/hexciri-splash/ui/${file##*/}"
    done

    # The hooks that start the splash, leave it running into the real
    # root, and take it down from an emergency shell.
    inst_hook pre-trigger 50 "$moddir/hexciri-splash-start.sh"
    inst_hook pre-pivot 90 "$moddir/hexciri-splash-late.sh"
    inst_hook emergency 50 "$moddir/hexciri-splash-emergency.sh"

    # The ICU stub wins over the real data library, however it got in.
    if [[ -n ${HEXCIRI_SPLASH_ICU_TMP:-} && -n ${HEXCIRI_SPLASH_ICU_DATA:-} && -f $HEXCIRI_SPLASH_ICU_TMP/${HEXCIRI_SPLASH_ICU_DATA##*/} ]]; then
        cp -f "$HEXCIRI_SPLASH_ICU_TMP/${HEXCIRI_SPLASH_ICU_DATA##*/}" "$initdir$HEXCIRI_SPLASH_ICU_DATA" 2>/dev/null || dwarn "hexciri-splash: could not place the empty ${HEXCIRI_SPLASH_ICU_DATA##*/}"
        rm -rf "$HEXCIRI_SPLASH_ICU_TMP"
    fi

    # $ORIGIN RUNPATHs in the installed ELFs abort dracut-install's
    # lazy resolver (buffer overflow); rewrite them to /usr/lib now,
    # while the copies are in the image and before that phase runs.
    hexciri_splash_fix_runpath
}
