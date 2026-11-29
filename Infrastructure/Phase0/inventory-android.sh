#!/usr/bin/env bash
# Phase 0 inventory for the phone (nix-on-droid or Termux).
#
# Read-only: it changes no settings, installs nothing, and never writes to
# shared storage.  The Git LFS probes that need writes belong to Phase 3.
#
#   bash Infrastructure/Phase0/inventory-android.sh [--sizes] [OUTPUT_DIR]
#
#   --sizes     also measure the music library with du.
#   OUTPUT_DIR  defaults to ~/LambdaMachinePhase0 (app-private storage).

set -u
export LC_ALL=C

measure_sizes=0
if [ "${1:-}" = "--sizes" ]; then
  measure_sizes=1
  shift
fi

music="${MUSIC_DIR:-/storage/emulated/0/Music}"
out_root="${1:-$HOME/LambdaMachinePhase0}"
out_dir="$out_root/android-$(date +%Y%m%d-%H%M%S)"
umask 077
mkdir -p "$out_dir" || exit 1
report="$out_dir/report.txt"

section() { printf '\n===== %s =====\n' "$1"; }

run() {
  printf '$ %s\n' "$*"
  "$@" 2>&1
  local status=$?
  [ "$status" -eq 0 ] || printf '[exit %s]\n' "$status"
}

have() { command -v "$1" >/dev/null 2>&1; }

prop() {
  if have getprop; then
    getprop "$1"
  elif [ -x /system/bin/getprop ]; then
    /system/bin/getprop "$1"
  fi
}

{
  printf 'LambdaMachine Phase 0 inventory: Android\nGenerated: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"

  section "Device and OS"
  printf 'Model: %s\n' "$(prop ro.product.model)"
  printf 'Android: %s (SDK %s)\n' "$(prop ro.build.version.release)" "$(prop ro.build.version.sdk)"
  printf 'Security patch: %s\n' "$(prop ro.build.version.security_patch)"
  run uname -a
  printf 'Environment: %s\n' "$( [ -d /nix/store ] && echo nix-on-droid || echo Termux)"

  section "Shared storage access"
  for dir in /storage/emulated/0 "$music" "$HOME/storage/shared"; do
    if [ -r "$dir" ]; then
      printf 'readable: %s\n' "$dir"
    else
      printf 'NOT readable: %s\n' "$dir"
    fi
  done
  run df -h "$HOME" /storage/emulated/0
  printf '$ mounts for /storage/emulated and /data\n'
  grep -E ' /storage/emulated| /data ' /proc/mounts 2>&1

  section "Music library"
  if [ -r "$music" ]; then
    printf 'Directories: %s\n' "$(find "$music" -type d 2>/dev/null | wc -l)"
    printf 'FLAC files: %s\n' "$(find "$music" -type f -iname '*.flac' 2>/dev/null | wc -l)"
    printf 'Other files: %s\n' "$(find "$music" -type f ! -iname '*.flac' 2>/dev/null | wc -l)"
    printf 'Symlinks: %s\n' "$(find "$music" -type l 2>/dev/null | wc -l)"
    printf 'Existing .git directories: %s\n' "$(find "$music" -maxdepth 4 -name .git 2>/dev/null | wc -l)"
    printf 'Existing .stfolder markers (Syncthing): %s\n' "$(find "$music" -maxdepth 2 -name .stfolder 2>/dev/null | wc -l)"
    if [ "$measure_sizes" -eq 1 ]; then
      run du -sh "$music"
    else
      printf 'Size skipped; rerun with --sizes.\n'
    fi
  fi

  section "Tools"
  for tool in git git-lfs ssh sha256sum rsync syncthing tailscale emacs nix; do
    if have "$tool"; then
      printf '%s: %s\n' "$tool" "$(command -v "$tool")"
    else
      printf '%s: not found\n' "$tool"
    fi
  done
  have git && run git --version
  have git-lfs && run git lfs version

  section "Network"
  if have ip; then
    run ip -brief address
    run ip route
  else
    printf 'ip: not available\n'
  fi
} >"$report" 2>&1

printf 'Wrote %s\n' "$report"
