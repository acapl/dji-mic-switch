#!/bin/bash
# DJI Mic Switch installer. It is safe to run again: it updates the files and keeps your settings.
#   ./install.sh              selector with Skydive and Wispr Flow
#   ./install.sh --flow-only  one press starts and stops Wispr Flow, without the selector
#   ./install.sh --no-launch  do not open Karabiner or ask for permissions (for tests)
set -euo pipefail
REPO="acapl/dji-mic-switch"
MODE=""; LAUNCH=1
for a in "$@"; do
  case "$a" in
    --flow-only) MODE=flow ;;
    --both) MODE=both ;;
    --no-launch) LAUNCH=0 ;;
    *) echo "Unknown option: $a" >&2; sed -n '2,5p' "$0" >&2; exit 2 ;;
  esac
done
say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mNote:\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mStop:\033[0m %s\n' "$*" >&2; exit 1; }

[ "$(uname)" = Darwin ] || die "This tool works only on macOS."
[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 ] || die "macOS 15 or later is necessary."
xcode-select -p >/dev/null 2>&1 || die "Run 'xcode-select --install', wait until it finishes, then run this script again."

# With "curl | bash" there is no local copy, so download one.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ ! -f "$HERE/scripts/rule.py" ]; then
  T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
  say "Download the source"
  curl -fsSL "https://github.com/$REPO/archive/refs/heads/main.tar.gz" | tar -xz -C "$T" --strip-components 1
  HERE="$T"
fi

KE="/Applications/Karabiner-Elements.app"; CLI="$KE/Contents/Helpers/karabiner_cli"
if [ ! -d "$KE" ]; then
  command -v brew >/dev/null || die "Install Karabiner-Elements from https://karabiner-elements.pqrs.org, then run this script again."
  say "Install Karabiner-Elements (macOS asks for your password)"
  brew install --cask karabiner-elements
fi
[ -x "$CLI" ] || die "This Karabiner-Elements version is too old. Update it, then run this script again."

D="$HOME/.config/karabiner/dji-selector"; KJ="$HOME/.config/karabiner/karabiner.json"
mkdir -p "$D"
if [ -z "$MODE" ] && [ ! -f "$D/config.json" ]; then
  MODE=both
  if [ ! -d /Applications/ChatGPT.app/Contents/Resources/Skydive.app ] && [ ! -d "$HOME/.codex/skydive/Skydive.app" ]; then
    MODE=flow; warn "Skydive is not on this Mac, so one press controls Wispr Flow. Run './install.sh --both' after you install Skydive."
  fi
fi
[ -d "/Applications/Wispr Flow.app" ] || warn "Wispr Flow is not in /Applications. Install it from https://wisprflow.ai."
[ -f "$D/config.json" ] || cp "$HERE/config.example.json" "$D/config.json"
if [ -n "$MODE" ]; then
  /usr/bin/python3 - "$D/config.json" "$MODE" <<'PY'
import json, sys
path, mode = sys.argv[1:]
with open(path) as f: c = json.load(f)
c["mode"] = mode
with open(path, "w") as f: json.dump(c, f, indent=2); f.write("\n")
PY
fi

say "Build the programs"
cp "$HERE/scripts/press.sh" "$HERE/scripts/skydive.sh" "$D/"; chmod 755 "$D/press.sh" "$D/skydive.sh"
/bin/bash "$HERE/scripts/build.sh"

say "Add the button rule to Karabiner"
LINT="$(mktemp -d)"
/usr/bin/python3 "$HERE/scripts/rule.py" print "$D/config.json" > "$LINT/rule.json"
"$CLI" --lint-complex-modifications "$LINT/rule.json" >/dev/null || die "Karabiner does not accept the rule. Update Karabiner-Elements to the latest version."
rm -rf "$LINT"
/usr/bin/python3 "$HERE/scripts/rule.py" install "$D/config.json" "$KJ"
if [ -f "$KJ" ]; then cp "$KJ" "$KJ.bak.$(date +%Y%m%d%H%M%S)"; fi
mv "$KJ.new" "$KJ"

if [ "$LAUNCH" = 1 ]; then
  open -g -a Karabiner-Elements
  if grep -q '"mode": "both"' "$D/config.json"; then open -g -n "$D/DJI Skydive.app" --args grant; fi
fi
cat <<'TXT'

Installed. On a new Mac, complete these steps:
  1. Karabiner asks for its permissions: allow the driver, Input Monitoring, and Accessibility.
  2. macOS asks for Accessibility for "DJI Skydive": turn it on. Flow-only mode does not need it.
  3. Connect the DJI receiver by USB. In Wispr Flow, select the microphone "Wireless Mic Rx".
  4. Press the button on the mic. Wait for an icon to light up, then press again.

Check the setup:  ./scripts/doctor.sh
TXT
