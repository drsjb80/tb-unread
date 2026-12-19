#!/bin/bash
# Sets up the menu-bar helper and builds the Thunderbird add-on.
# Safe to run again after changes.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
HOST_NAME="tb_unread_menubar"
EXTENSION_ID="unread-menubar@localhost"
# Thunderbird reads this folder. (Firefox uses the one under
# "Application Support", which Thunderbird ignores.)
MANIFEST_DIR="$HOME/Library/Mozilla/NativeMessagingHosts"
LOG_FILE="$HOME/Library/Logs/tb_unread_menubar.log"
LAUNCHER="$PROJECT_DIR/host/launch.sh"

echo "1. Python environment"
if [ ! -x "$PROJECT_DIR/.venv/bin/python" ]; then
    python3 -m venv "$PROJECT_DIR/.venv"
fi
"$PROJECT_DIR/.venv/bin/pip" install --quiet -r "$PROJECT_DIR/requirements.txt"

echo "2. Launcher Thunderbird will start"
cat > "$LAUNCHER" <<EOF
#!/bin/bash
# Errors go to a log file so a failed start is easy to diagnose.
echo "\$(date '+%F %T') started by Thunderbird" >> "$LOG_FILE"
exec "$PROJECT_DIR/.venv/bin/python" "$PROJECT_DIR/host/tb_unread_host.py" "\$@" 2>> "$LOG_FILE"
EOF
chmod 755 "$LAUNCHER"

echo "3. Native-messaging registration"
mkdir -p "$MANIFEST_DIR"
# Let Python write the JSON so paths with quotes or spaces are escaped correctly.
"$PROJECT_DIR/.venv/bin/python" - "$MANIFEST_DIR/$HOST_NAME.json" "$LAUNCHER" \
    "$HOST_NAME" "$EXTENSION_ID" <<'EOF'
import json, sys
target, launcher, name, extension_id = sys.argv[1:5]
manifest = {
    "name": name,
    "description": "Menu-bar unread counts for Thunderbird",
    "path": launcher,
    "type": "stdio",
    "allowed_extensions": [extension_id],
}
with open(target, "w") as handle:
    json.dump(manifest, handle, indent=2)
EOF

echo "4. Add-on package"
mkdir -p "$PROJECT_DIR/dist"
rm -f "$PROJECT_DIR/dist/unread-menubar.xpi"
(cd "$PROJECT_DIR/extension" && zip -q "$PROJECT_DIR/dist/unread-menubar.xpi" \
    manifest.json background.js settings.js display.js \
    options.html options.js)

echo
echo "Done. Now in Thunderbird: Tools > Add-ons and Themes > gear icon >"
echo "Install Add-on From File... and choose:"
echo "  $PROJECT_DIR/dist/unread-menubar.xpi"
