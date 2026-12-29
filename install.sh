#!/bin/bash
# Install the Claude Code custom status line on this machine.
# - copies statusline.sh to <claude-home>/scripts/
# - merges the "statusLine" key into <claude-home>/settings.json (backup is created)
#
# Usage: ./install.sh [-d|--claude-home DIR]
#   Claude home resolution order: --claude-home, $CLAUDE_CONFIG_DIR, ~/.claude
set -euo pipefail

usage() {
    cat <<EOF
Usage: $(basename "$0") [-d|--claude-home DIR]

Options:
  -d, --claude-home DIR   Claude Code home folder to install into
                          (default: \$CLAUDE_CONFIG_DIR if set, otherwise ~/.claude)
  -h, --help              Show this help
EOF
}

CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-${HOME}/.claude}"

while [ $# -gt 0 ]; do
    case "$1" in
        -d|--claude-home)
            if [ $# -lt 2 ] || [ -z "$2" ]; then
                echo "Error: $1 requires a directory argument" >&2
                usage >&2
                exit 1
            fi
            CLAUDE_DIR="$2"
            shift 2
            ;;
        --claude-home=*)
            CLAUDE_DIR="${1#*=}"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Error: unknown argument: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

# Expand a leading ~ (e.g. when the path was passed quoted) and strip trailing slash
case "$CLAUDE_DIR" in
    "~") CLAUDE_DIR="$HOME" ;;
    "~/"*) CLAUDE_DIR="${HOME}/${CLAUDE_DIR#"~/"}" ;;
esac
CLAUDE_DIR="${CLAUDE_DIR%/}"

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_SCRIPT="${CLAUDE_DIR}/scripts/statusline.sh"
SETTINGS="${CLAUDE_DIR}/settings.json"

for dep in jq bc git; do
    if ! command -v "$dep" >/dev/null 2>&1; then
        echo "Missing dependency: $dep (macOS: brew install $dep)" >&2
        exit 1
    fi
done

echo "Claude home: $CLAUDE_DIR"

mkdir -p "${CLAUDE_DIR}/scripts"
cp "${SRC_DIR}/statusline.sh" "$TARGET_SCRIPT"
chmod +x "$TARGET_SCRIPT"
echo "Installed script: $TARGET_SCRIPT"

# Command written to settings.json: keep it ~-relative when under $HOME,
# and quote it if it contains spaces (the command is run through a shell).
COMMAND_PATH="$TARGET_SCRIPT"
case "$COMMAND_PATH" in
    "${HOME}/"*) COMMAND_PATH="~/${COMMAND_PATH#"${HOME}/"}" ;;
esac
case "$COMMAND_PATH" in
    *" "*)
        case "$COMMAND_PATH" in
            "~/"*) COMMAND_PATH="~/\"${COMMAND_PATH#"~/"}\"" ;;
            *) COMMAND_PATH="\"${COMMAND_PATH}\"" ;;
        esac
        ;;
esac

snippet="$(jq --arg cmd "$COMMAND_PATH" '.statusLine.command = $cmd' "${SRC_DIR}/settings.snippet.json")"

if [ -f "$SETTINGS" ]; then
    backup="${SETTINGS}.bak.$(date +%Y%m%d%H%M%S)"
    cp "$SETTINGS" "$backup"
    echo "Backup created: $backup"
    tmp="$(mktemp)"
    jq --argjson snippet "$snippet" '. * $snippet' "$SETTINGS" > "$tmp"
    mv "$tmp" "$SETTINGS"
else
    printf '%s\n' "$snippet" > "$SETTINGS"
fi
echo "Updated settings: $SETTINGS (statusLine.command = $COMMAND_PATH)"

echo "Done. Restart Claude Code to see the status line."
