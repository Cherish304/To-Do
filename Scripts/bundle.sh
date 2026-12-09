#!/usr/bin/env bash
# Build the local To-Do app and bundle its native task CLI.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${1:-release}"
OUTPUT="${2:-$ROOT/build}"

cd "$ROOT"
swift build -c "$CONFIG"
BIN="$(swift build -c "$CONFIG" --show-bin-path)"

mkdir -p "$OUTPUT"
APP="$OUTPUT/To-Do.app"
STAGING="$(mktemp -d "$OUTPUT/.todo.XXXXXXXX")"
trap 'rm -rf "$STAGING"' EXIT
BUNDLE="$STAGING/To-Do.app"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
cp "$BIN/To-Do" "$BIN/todo" "$BUNDLE/Contents/MacOS/"
cp "$ROOT/Resources/Info.plist" "$BUNDLE/Contents/"
cp "$ROOT/Resources/AppIcon.icns" "$ROOT/Resources/DeveloperAvatar.png" "$ROOT/LICENSE" "$BUNDLE/Contents/Resources/"

codesign --force --sign - "$BUNDLE/Contents/MacOS/todo"
codesign --force --sign - "$BUNDLE"
codesign --verify --deep --strict "$BUNDLE"

rm -rf "$APP"
mv "$BUNDLE" "$APP"
echo "Built $APP"
