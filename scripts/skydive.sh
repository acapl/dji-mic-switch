#!/bin/sh
# Skydive choice: close the selector, then start Skydive with voice.
# Keep this as ONE shell_command in the Karabiner rule. With two, only the last one had an effect.
D="$HOME/.config/karabiner/dji-selector"
echo "$(date "+%F %T") Skydive chosen" >> "$D/press.log"
/usr/bin/pkill -x dji-selector
/usr/bin/open -g -n "$D/DJI Skydive.app" --args start >> "$D/press.log" 2>&1
