#!/bin/bash
# Remove the button rule, the programs, and the Accessibility permission. Karabiner-Elements stays.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
D="$HOME/.config/karabiner/dji-selector"; KJ="$HOME/.config/karabiner/karabiner.json"
if [ -f "$KJ" ]; then
  /usr/bin/python3 "$HERE/scripts/rule.py" remove "$KJ"
  cp "$KJ" "$KJ.bak.$(date +%Y%m%d%H%M%S)"; mv "$KJ.new" "$KJ"
fi
if [ "${1:-}" != --keep-permission ]; then tccutil reset Accessibility local.dji-skydive >/dev/null 2>&1 || true; fi
if [ -f "$D/sign.keychain-db" ]; then security delete-keychain "$D/sign.keychain-db" 2>/dev/null || true; fi
rm -rf "$D"
echo "Removed. To remove Karabiner-Elements too, run: brew uninstall --cask karabiner-elements"
