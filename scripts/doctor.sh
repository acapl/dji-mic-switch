#!/bin/bash
# Check the setup. This script changes nothing and does not start the microphone.
D="$HOME/.config/karabiner/dji-selector"; KJ="$HOME/.config/karabiner/karabiner.json"; BAD=0
ok() { printf '  \033[32mOK\033[0m    %s\n' "$1"; }
no() { printf '  \033[31mFIX\033[0m   %s\n        %s\n' "$1" "$2"; BAD=1; }
check() { if eval "$1" >/dev/null 2>&1; then ok "$2"; else no "$2" "$3"; fi; }
echo "DJI Mic Switch"
check '[ -d /Applications/Karabiner-Elements.app ]' "Karabiner-Elements is installed" "Run ./install.sh"
check 'systemextensionsctl list | grep -i "pqrs.*activated enabled"' "The Karabiner driver is on" "System Settings > General > Login Items & Extensions > Driver Extensions"
check 'pgrep -f Karabiner-Core-Service' "Karabiner runs" "Open Karabiner-Elements and allow its permissions"
check 'grep "DJI Mic button" "$KJ"' "The button rule is active" "Run ./install.sh"
check 'ioreg -p IOUSB -l -w0 | grep "Wireless Mic Rx"' "The DJI receiver is connected" "Connect the receiver by USB, not Bluetooth"
check '[ -d "/Applications/Wispr Flow.app" ]' "Wispr Flow is installed" "https://wisprflow.ai"
if grep -q '"mode": "both"' "$D/config.json" 2>/dev/null; then
  check '[ -d /Applications/ChatGPT.app/Contents/Resources/Skydive.app ] || [ -d "$HOME/.codex/skydive/Skydive.app" ]' "Skydive is installed" "Install the ChatGPT app, or run ./install.sh --flow-only"
  check 'codesign --verify "$D/DJI Skydive.app"' "The helper app is signed" "Run ./install.sh"
  if [ -d "$D/DJI Skydive.app" ]; then
    n=$(grep -c ' status: ' "$D/skydive.log" 2>/dev/null); n=${n:-0}
    open -g -n "$D/DJI Skydive.app" --args status
    for _ in 1 2 3 4 5 6 7 8 9 10; do sleep 0.3; [ "$(grep -c ' status: ' "$D/skydive.log" 2>/dev/null || true)" != "$n" ] && break; done
    check 'grep " status: " "$D/skydive.log" | tail -1 | grep "permission is on"' "The helper has the Accessibility permission" "System Settings > Privacy & Security > Accessibility > DJI Skydive"
  fi
fi
echo; echo "Last button presses:"; tail -5 "$D/press.log" 2>/dev/null || echo "  none"
exit $BAD
