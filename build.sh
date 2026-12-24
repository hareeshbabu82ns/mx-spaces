#!/bin/zsh
# Build, test, sign and install MXSpaces, then restart it.
#
# Nothing installed is touched until the new build has passed its tests and is signed with the stable
# local identity (that signature is what lets macOS keep the permissions across rebuilds). If the new
# version doesn't start, the previous one is put back.
#
#   ./build.sh          build, test, install and restart
#   ./build.sh --check  build and test only
set -euo pipefail
cd "${0:A:h}"

APP=~/Applications/MXSpaces.app
ID=local.hareesh.mxspaces
KC="$PWD/signing/mxspaces.keychain-db"
LOG=~/Library/Logs/MXSpaces.log
MIN_MACOS=27.0
TARGET="$(uname -m)-apple-macos$MIN_MACOS"
BUILD=$(date +%Y%m%d.%H%M%S)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

fail() { print -u2 "build.sh: $1"; exit 1 }

echo "Building for $TARGET, and testing…"
NEW="$WORK/MXSpaces.app"
mkdir -p "$NEW/Contents/MacOS"
# At the same time, because they don't depend on each other. Both must succeed.
{ swiftc -target "$TARGET" Bindings.swift Core.swift tests/main.swift -o "$WORK/tests" && "$WORK/tests" } &
TESTS=$!
{ swiftc -target "$TARGET" Bindings.swift Core.swift Menu.swift Window.swift tests/ui/main.swift -o "$WORK/ui-tests" && "$WORK/ui-tests" } &
UI_TESTS=$!
swiftc -O -target "$TARGET" Bindings.swift Core.swift Menu.swift Window.swift main.swift -o "$NEW/Contents/MacOS/MXSpaces" &
APP_BUILD=$!
OK=1
wait $TESTS || { print -u2 "tests failed"; OK=0 }
wait $UI_TESTS || { print -u2 "menu and window tests failed"; OK=0 }
wait $APP_BUILD || { print -u2 "the app did not build"; OK=0 }
(( OK )) || fail "nothing was installed"
cat > "$NEW/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$ID</string>
<key>CFBundleExecutable</key><string>MXSpaces</string>
<key>CFBundleName</key><string>MXSpaces</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>CFBundleVersion</key><string>$BUILD</string>
<key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
<key>LSUIElement</key><true/>
<key>NSInputMonitoringUsageDescription</key><string>MXSpaces talks to your Logitech mouse to use the thumb gesture button.</string>
</dict></plist>
PLIST
plutil -lint -s "$NEW/Contents/Info.plist"

echo "Signing…"
security unlock-keychain -p mxspaces "$KC"
# The hardened runtime keeps other programs from loading code into an app with these permissions.
codesign --force --options runtime --keychain "$KC" -s "MXSpaces Local Signing" -i "$ID" "$NEW"
codesign --verify --strict "$NEW" || fail "the signature is not valid, nothing was installed"
requirement() { codesign -d -r- "$1" 2>/dev/null | sed -n 's/^designated => //p' }
if [[ -d "$APP" && "$(requirement "$APP")" != "$(requirement "$NEW")" ]]; then
    fail "signed differently from the installed app, so macOS would drop its permissions. Nothing was installed"
fi
[[ "${1:-}" == "--check" ]] && { echo "Everything passed. Nothing was installed."; exit 0 }

# The app is replaced inside its folder, so the login item keeps pointing at it.
stop() { pkill -x MXSpaces || return 0; for _ in {1..30}; do pgrep -qx MXSpaces || return 0; sleep 0.1; done; pkill -9 -x MXSpaces || true; sleep 0.3 }
put() { mkdir -p "$APP"; rm -rf "$APP/Contents"; ditto "$1/Contents" "$APP/Contents" }

echo "Installing…"
[[ -d "$APP/Contents" ]] && { mkdir -p "$WORK/old"; ditto "$APP/Contents" "$WORK/old/Contents" }
stop
put "$NEW"
open "$APP"

started() {   # it logged this build, and is still running a few seconds later
    for _ in {1..50}; do
        if grep -q "starting (build $BUILD" "$LOG" 2>/dev/null; then sleep 3; pgrep -qx MXSpaces; return; fi
        sleep 0.2
    done
    return 1
}
if ! started; then
    [[ -d "$WORK/old" ]] || fail "the new version did not start. See $LOG"
    stop; put "$WORK/old"; open "$APP"
    fail "the new version did not start, so the previous one was put back. See $LOG"
fi
echo "Installed build $BUILD:"
grep -A 20 "starting (build $BUILD" "$LOG" | sed 's/^/  /'
