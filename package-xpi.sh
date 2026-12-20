#!/bin/bash
# Packages the Thunderbird add-on into dist/unread-menubar.xpi.
# Used by install.sh and by CI, so the file list lives in one place.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
XPI="$PROJECT_DIR/dist/unread-menubar.xpi"

mkdir -p "$PROJECT_DIR/dist"
rm -f "$XPI"
(cd "$PROJECT_DIR/extension" && zip -q -X "$XPI" \
    manifest.json background.js settings.js display.js helperstatus.js \
    options.html options.js icons/icon.svg)

echo "Add-on package: $XPI"
