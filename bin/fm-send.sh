#!/usr/bin/env bash
# Send one line of literal text to a crewmate window, then Enter.
# Usage: fm-send.sh <window> <text...>
#   <window> may be a bare window name (fm-xyz) or session:window.
# Special keys instead of text: fm-send.sh <window> --key Escape   (or Enter, C-c, ...)
set -eu

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
"$SCRIPT_DIR/fm-guard.sh" || true
# shellcheck source=bin/fm-backend.sh
. "$SCRIPT_DIR/fm-backend.sh"

TARGET=$1
shift

if [ "${1:-}" = "--key" ]; then
  fm_backend_send_key "$TARGET" "$2"
else
  fm_backend_send_text "$TARGET" "$@"
fi
