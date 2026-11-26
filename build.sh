#!/bin/zsh
# Builds "AoE Deadlines.app" (companion app + Notification Center widget)
# using only the Command Line Tools (no Xcode project needed).
#
#   ./build.sh                 build for this Mac's architecture
#   ./build.sh --install       build, install in ~/Applications and launch
#   ./build.sh --zip           universal build (Apple Silicon + Intel) zipped in dist/
#
# VERSION=1.2 ./build.sh --zip   sets the app version (default: 1.0)
set -euo pipefail
cd "${0:A:h}"

MODE="${1:-}"
VERSION="${VERSION:-1.0}"
SDK="$(xcrun --show-sdk-path)"
OUT=build
APP="$OUT/AoE Deadlines.app"
APPEX="$APP/Contents/PlugIns/AoEWidget.appex"

if [[ "$MODE" == "--zip" ]]; then ARCHS=(arm64 x86_64); else ARCHS=("$(uname -m)"); fi

rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APPEX/Contents/MacOS" "$OUT/obj"

# compile <name> <extra flags...> -- <sources...>   → universal binary in $OUT/obj/<name>
compile() {
  local name=$1; shift
  local flags=() srcs=() slices=()
  while [[ $1 != -- ]]; do flags+=("$1"); shift; done; shift
  srcs=("$@")
  for arch in $ARCHS; do
    xcrun swiftc -O -target "$arch-apple-macos14.0" -sdk "$SDK" -parse-as-library \
      -module-name "$name" "${flags[@]}" "${srcs[@]}" \
      -framework WidgetKit -framework SwiftUI \
      -o "$OUT/obj/$name-$arch"
    slices+=("$OUT/obj/$name-$arch")
  done
  lipo -create "${slices[@]}" -output "$OUT/obj/$name"
}

echo "→ widget ($ARCHS)"
compile AoEWidget -application-extension -Xlinker -e -Xlinker _NSExtensionMain -- Shared/*.swift Widget/*.swift
cp "$OUT/obj/AoEWidget" "$APPEX/Contents/MacOS/AoEWidget"
cp Resources/Widget-Info.plist "$APPEX/Contents/Info.plist"

echo "→ app ($ARCHS)"
compile AoEDeadlines -- Shared/*.swift App/*.swift
cp "$OUT/obj/AoEDeadlines" "$APP/Contents/MacOS/AoEDeadlines"
cp Resources/App-Info.plist "$APP/Contents/Info.plist"

for plist in "$APP/Contents/Info.plist" "$APPEX/Contents/Info.plist"; do
  plutil -replace CFBundleShortVersionString -string "$VERSION" "$plist"
done
rm -rf "$OUT/obj"

echo "→ sign (ad-hoc)"
codesign --force --sign - --entitlements Resources/Widget.entitlements "$APPEX"
codesign --force --sign - "$APP"

case "$MODE" in
  --install)
    # Replace the copy in /Applications if there is one (e.g. installed from the
    # release zip), otherwise use ~/Applications. Keep a single copy so that
    # macOS loads the widget from the build we just made.
    SYS="/Applications/AoE Deadlines.app"
    USR="$HOME/Applications/AoE Deadlines.app"
    LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
    if [[ -d "$SYS" ]]; then DEST="$SYS"; OTHER="$USR"; else DEST="$USR"; OTHER="$SYS"; fi
    pkill -x AoEDeadlines 2>/dev/null || true
    if [[ -d "$OTHER" ]]; then
      "$LSREGISTER" -u "$OTHER" 2>/dev/null || true
      rm -rf "$OTHER"
    fi
    mkdir -p "${DEST:h}"
    rm -rf "$DEST"
    cp -R "$APP" "$DEST"
    "$LSREGISTER" -f "$DEST"
    pkill -x chronod 2>/dev/null || true   # make the widget host rescan extensions
    open "$DEST"
    echo "Installé dans $DEST"
    ;;
  --zip)
    mkdir -p dist
    rm -f dist/AoE-Deadlines.zip
    ditto -c -k --keepParent "$APP" dist/AoE-Deadlines.zip
    echo "Archive : dist/AoE-Deadlines.zip"
    ;;
esac
echo "OK"
