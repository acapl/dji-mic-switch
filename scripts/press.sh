#!/bin/sh
# First press: if Skydive is or was in use, the helper stops it. Else show the selector.
D="$HOME/.config/karabiner/dji-selector"
echo "$(date "+%F %T") first press" >> "$D/press.log"
tail -n 100 "$D/press.log" > "$D/press.tmp" && mv "$D/press.tmp" "$D/press.log"
/usr/bin/pkill -x dji-selector
if [ -e "$D/session" ] || "$D/skydive-listening" >/dev/null 2>&1; then
  exec /usr/bin/open -g -n "$D/DJI Skydive.app" --args press
fi
exec "$D/dji-selector"
