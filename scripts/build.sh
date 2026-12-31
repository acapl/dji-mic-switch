#!/bin/bash
# Build the three small programs into the install folder and sign the helper app.
# The certificate is made on this Mac and stays here. A fixed certificate lets macOS
# keep the Accessibility permission after an update.
set -euo pipefail
SRC="$(cd "$(dirname "$0")/../src" && pwd)"
D="$HOME/.config/karabiner/dji-selector"; APP="$D/DJI Skydive.app"
K="$D/sign.keychain-db"; PASS="$D/.sign-pass"
mkdir -p "$APP/Contents/MacOS"

swiftc -O "$SRC/selector.swift" -o "$D/dji-selector"
swiftc -O "$SRC/listening.swift" -o "$D/skydive-listening"
swiftc -O "$SRC/skydive.swift" -o "$APP/Contents/MacOS/dji-skydive"
cp "$SRC/Info.plist" "$APP/Contents/Info.plist"

if [ ! -f "$K" ]; then
  (
    umask 077
    T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
    /usr/bin/openssl rand -hex 16 > "$PASS"; PW="$(cat "$PASS")"
    cat > "$T/cert.cnf" <<'CNF'
[req]
distinguished_name=d
x509_extensions=e
prompt=no
[d]
CN=DJI Skydive Local
[e]
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
basicConstraints=critical,CA:false
CNF
    /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$T/cert.cnf" -keyout "$T/k.pem" -out "$T/c.pem" 2>/dev/null
    /usr/bin/openssl pkcs12 -export -inkey "$T/k.pem" -in "$T/c.pem" -out "$T/c.p12" -passout "pass:$PW"
    security create-keychain -p "$PW" "$K"
    security set-keychain-settings "$K"
    security unlock-keychain -p "$PW" "$K"
    security import "$T/c.p12" -k "$K" -P "$PW" -T /usr/bin/codesign >/dev/null
    security set-key-partition-list -S apple-tool:,apple: -s -k "$PW" "$K" >/dev/null 2>&1
  )
fi

# codesign finds the certificate only through the keychain search list: add it, then restore the list.
OLD=()
while IFS= read -r line; do line="${line#*\"}"; OLD+=("${line%\"*}"); done < <(security list-keychains -d user)
trap 'security list-keychains -d user -s ${OLD[@]+"${OLD[@]}"}' EXIT
security list-keychains -d user -s ${OLD[@]+"${OLD[@]}"} "$K"
security unlock-keychain -p "$(cat "$PASS")" "$K"
HASH="$(security find-identity -p codesigning "$K" | awk '/DJI Skydive Local/{print $2; exit}')"
OUT="$(codesign -f -s "$HASH" --keychain "$K" "$APP" 2>&1)" || { echo "codesign failed: $OUT" >&2; exit 1; }
codesign --verify "$APP"
