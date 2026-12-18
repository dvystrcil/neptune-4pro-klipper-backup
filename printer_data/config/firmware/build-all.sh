#!/bin/bash
# Build Kalico firmware for every Neptune MCU from the saved per-board configs.
# Builds only. It never flashes. Output goes OUTSIDE the Kalico git tree, so
# Moonraker never sees ~/klipper as dirty, and ~/klipper/.config is untouched.
#
#   ./build-all.sh            build every board
#   ./build-all.sh eddy nhk   build only the boards named
#
# Config files: ~/printer_data/config/firmware/<board>.config (in klipper-backup)
# Output:       ~/firmware-builds/<board>/klipper.{bin,uf2} + build.log
set -euo pipefail
KLIPPER=${KLIPPER:-$HOME/klipper}
CFG_DIR=$(cd "$(dirname "$0")" && pwd)
OUT_ROOT=${OUT_ROOT:-$HOME/firmware-builds}
JOBS=${JOBS:-2}            # 976 MB RAM host: keep this low
BOARDS=(main nhk eddy awd_sync pico_mmu chamber)
[ $# -gt 0 ] && BOARDS=("$@")

ver=$(git -C "$KLIPPER" describe --tags --always --dirty)
echo "Kalico $ver"
fail=0
for b in "${BOARDS[@]}"; do
  cfg="$CFG_DIR/$b.config"
  out="$OUT_ROOT/$b/"
  [ -f "$cfg" ] || { echo "MISSING $cfg"; fail=1; continue; }
  rm -rf "$out"; mkdir -p "$out"
  if make -C "$KLIPPER" KCONFIG_CONFIG="$cfg" OUT="$out" olddefconfig >"$out/build.log" 2>&1 &&
     make -C "$KLIPPER" KCONFIG_CONFIG="$cfg" OUT="$out" -j"$JOBS" >>"$out/build.log" 2>&1; then
    art="$out"klipper.bin; [ -f "$out"klipper.uf2 ] && art="$out"klipper.uf2
    sz=$(stat -c %s "$art")
    echo "OK    $b  $(basename "$art") ${sz}B  $(grep -m1 '^CONFIG_MCU=' "$cfg")"
    echo "$ver" > "$out/VERSION"
  else
    echo "FAIL  $b  (tail of $out/build.log:)"; tail -5 "$out/build.log"; fail=1
  fi
done
exit $fail
