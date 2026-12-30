# Keyboard Shortcuts › Mission Control on Ctrl-Cmd-H/J/K/L, Shift for the
# variant. Only these entries of com.apple.symbolichotkeys are merged in
# (`defaults write -dict-add`); system.defaults.CustomUserPreferences would
# replace the whole AppleSymbolicHotKeys dict and drop every other shortcut.
# The Dock reads the Space shortcuts only when it starts, so it is restarted.
{ config, lib, ... }:

let
  ctrlCmd = 1310720; # NSEventModifierFlagControl | Command
  ctrlCmdShift = 1441792; # ... | Shift
  # Symbolic hotkey ID -> [ ASCII character, virtual key code, modifiers ].
  hotkeys = {
    "32" = [
      107
      40
      ctrlCmd
    ]; # Mission Control: k
    "34" = [
      107
      40
      ctrlCmdShift
    ]; # Mission Control (slow)
    "33" = [
      106
      38
      ctrlCmd
    ]; # Application windows: j
    "35" = [
      106
      38
      ctrlCmdShift
    ]; # Application windows (slow)
    "79" = [
      104
      4
      ctrlCmd
    ]; # Move left a Space: h
    "80" = [
      104
      4
      ctrlCmdShift
    ]; # Move left a Space (slow)
    "81" = [
      108
      37
      ctrlCmd
    ]; # Move right a Space: l
    "82" = [
      108
      37
      ctrlCmdShift
    ]; # Move right a Space (slow)
  };
  entry =
    id: params:
    let
      ints = lib.concatMapStrings (n: "<integer>${toString n}</integer>") params;
    in
    "${id} '<dict><key>enabled</key><true/><key>value</key><dict>"
    + "<key>parameters</key><array>${ints}</array>"
    + "<key>type</key><string>standard</string></dict></dict>'";
  user = lib.escapeShellArg config.system.primaryUser;
  asUser = cmd: ''launchctl asuser "$(id -u -- ${user})" sudo --user=${user} -- ${cmd}'';
  current = asUser "defaults read com.apple.symbolichotkeys AppleSymbolicHotKeys 2>/dev/null";
in
{
  system.activationScripts.postActivation.text = lib.mkAfter ''
    echo "setting Mission Control shortcuts..." >&2
    hotkeysBefore=$(${current} | md5)
    ${asUser "defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add ${lib.concatStringsSep " " (lib.mapAttrsToList entry hotkeys)}"}
    if [ "$hotkeysBefore" != "$(${current} | md5)" ]; then
      ${asUser "/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u"}
      killall -qu ${user} Dock || true
    fi
  '';
}
