#!/bin/bash
# Phase 0 inventory for a Mac (lambdamachine-infrastructure-master-spec.md, section 18).
#
# Read-only: it changes no settings, needs no sudo, and installs nothing.
# Serial numbers, hardware UUIDs, MAC addresses, and Syncthing keys are redacted.
# The report holds network and device details, so it is written outside the
# repository, to a directory only you can read:
#
#   Infrastructure/Phase0/inventory-macos.sh [--sizes] [OUTPUT_DIR]
#
#   --sizes     also measure ~/Music and model directories with du (slow).
#   OUTPUT_DIR  defaults to ~/LambdaMachinePhase0.

set -u
export LC_ALL=C

measure_sizes=0
if [ "${1:-}" = "--sizes" ]; then
  measure_sizes=1
  shift
fi

out_root="${1:-$HOME/LambdaMachinePhase0}"
host="$(scutil --get LocalHostName 2>/dev/null || hostname -s)"
out_dir="$out_root/$host-$(date +%Y%m%d-%H%M%S)"
umask 077
mkdir -p "$out_dir" || exit 1
report="$out_dir/report.txt"

redact() {
  sed -E \
    -e 's/(Serial Number[^:]*: ).*/\1[redacted]/' \
    -e 's/(Hardware UUID: ).*/\1[redacted]/' \
    -e 's/(Provisioning UDID: ).*/\1[redacted]/' \
    -e 's/(ether |MAC Address: )([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}/\1[redacted]/'
}

section() {
  printf '\n===== %s =====\n' "$1"
}

# Run a command, keeping its output and its failure visible in the report.
run() {
  printf '$ %s\n' "$*"
  "$@" 2>&1 | redact
  local status=${PIPESTATUS[0]}
  [ "$status" -eq 0 ] || printf '[exit %s]\n' "$status"
}

have() { command -v "$1" >/dev/null 2>&1; }

{
  printf 'LambdaMachine Phase 0 inventory: %s\nGenerated: %s\n' "$host" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"

  section "OS and hardware"
  run sw_vers
  run uname -a
  run sysctl -n machdep.cpu.brand_string hw.physicalcpu hw.logicalcpu hw.memsize
  run system_profiler SPHardwareDataType
  run system_profiler SPDisplaysDataType
  run sysctl kern.hv_support

  section "Storage"
  run df -h
  run diskutil list
  run diskutil apfs list
  run system_profiler SPStorageDataType

  section "Network interfaces and routes"
  run ifconfig
  run netstat -rn
  run scutil --dns
  run networksetup -listallnetworkservices
  run scutil --nc list

  section "Forwarding (spec 12.2: the iMac must not be a transit path)"
  run sysctl net.inet.ip.forwarding net.inet6.ip6.forwarding

  section "Listening sockets"
  run lsof -nP -iTCP -sTCP:LISTEN
  run lsof -nP -iUDP

  section "Host security"
  run /usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate
  run /usr/libexec/ApplicationFirewall/socketfilterfw --getstealthmode
  run /usr/libexec/ApplicationFirewall/socketfilterfw --getblockall
  run fdesetup status
  run csrutil status
  run spctl --status
  run launchctl print-disabled system
  printf 'pf state needs root; to check it yourself: sudo pfctl -s info\n'
  printf 'Remote Login needs root; to check it yourself: sudo systemsetup -getremotelogin\n'

  section "Tailscale"
  if have tailscale; then
    run tailscale version
    run tailscale status
  else
    printf 'tailscale: not installed\n'
  fi

  section "Syncthing"
  st_config="$HOME/Library/Application Support/Syncthing/config.xml"
  if [ -r "$st_config" ]; then
    printf 'Folders (id | label | path | type):\n'
    xmllint --xpath '//configuration/folder' "$st_config" 2>/dev/null |
      grep -oE '<folder [^>]*>' |
      sed -E 's/.* id="([^"]*)".* label="([^"]*)".* path="([^"]*)".* type="([^"]*)".*/  \1 | \2 | \3 | \4/'
    printf 'Devices (name | first block of device ID):\n'
    xmllint --xpath '//configuration/device' "$st_config" 2>/dev/null |
      grep -oE '<device [^>]*>' |
      sed -E 's/.* id="([A-Z0-9]{7})[^"]*".* name="([^"]*)".*/  \2 | \1/'
    printf 'GUI address: '
    xmllint --xpath 'string(//configuration/gui/address)' "$st_config" 2>/dev/null
    printf '\n'
  else
    printf 'Syncthing config not found at %s\n' "$st_config"
  fi

  section "Backups"
  run tmutil destinationinfo
  run tmutil latestbackup

  section "Virtualization"
  utm_dir="$HOME/Library/Containers/com.utmapp.UTM/Data/Documents"
  if [ -d "$utm_dir" ]; then
    run ls -la "$utm_dir"
  else
    printf 'No UTM documents directory\n'
  fi
  for app in UTM "VMware Fusion" "Parallels Desktop" OrbStack Docker; do
    [ -d "/Applications/$app.app" ] && printf 'Installed: %s\n' "$app"
  done

  section "Non-Apple launchd jobs"
  printf '$ launchctl list (com.apple.* omitted)\n'
  launchctl list 2>&1 | grep -v 'com\.apple\.'
  run ls -la /Library/LaunchDaemons /Library/LaunchAgents "$HOME/Library/LaunchAgents"

  section "Nix and nix-darwin"
  run readlink /run/current-system
  run nix --version
  if [ -d "$HOME/LambdaMachine/.git" ]; then
    run git -C "$HOME/LambdaMachine" log -1 --format='%h %ad %s' --date=short
  fi

  section "Git, Git LFS, and AI tooling"
  for tool in git git-lfs ssh llama-server ollama mlx_lm.server emacs; do
    if have "$tool"; then
      printf '%s: %s\n' "$tool" "$(command -v "$tool")"
    else
      printf '%s: not found\n' "$tool"
    fi
  done
  run git --version
  have git-lfs && run git lfs version

  section "Data sizes"
  if [ "$measure_sizes" -eq 1 ]; then
    for dir in "$HOME/Music" "$HOME/.cache/llama.cpp" "$HOME/.ollama/models" "$HOME/.cache/huggingface"; do
      [ -d "$dir" ] && run du -sh "$dir"
    done
  else
    printf 'Skipped; rerun with --sizes to measure ~/Music and model directories.\n'
  fi
} >"$report" 2>&1

printf 'Wrote %s\n' "$report"
