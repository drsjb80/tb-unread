#!/bin/bash
# Builds the menu-bar helper from source, registers it with Thunderbird,
# and packages the Thunderbird add-on. Safe to run again after changes.
#
# Needs Apple's Command Line Tools (xcode-select --install) for `swift`.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
HELPER_DIR="$PROJECT_DIR/helper"

echo "1. Building the helper"
swift build --package-path "$HELPER_DIR" -c release
BIN_DIR="$(swift build --package-path "$HELPER_DIR" -c release --show-bin-path)"

echo "2. Registering it with Thunderbird"
"$BIN_DIR/tb-unread-setup" --helper "$BIN_DIR/tb-unread"

echo "3. Packaging the add-on"
mkdir -p "$PROJECT_DIR/dist"
rm -f "$PROJECT_DIR/dist/unread-menubar.xpi"
(cd "$PROJECT_DIR/extension" && zip -q "$PROJECT_DIR/dist/unread-menubar.xpi" \
    manifest.json background.js settings.js display.js \
    options.html options.js icons/icon.svg)

echo
echo "Add-on package: $PROJECT_DIR/dist/unread-menubar.xpi"
echo "Install it in Thunderbird: Tools > Add-ons and Themes > gear icon >"
echo "Install Add-on From File..."
