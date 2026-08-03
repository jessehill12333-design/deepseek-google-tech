#!/usr/bin/env bash
# Record only this top-level parent; nested run.sh calls inherit the guard.
# shellcheck source=/dev/null
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)/_code/_maintenance/record-script-usage.sh"
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_NAME="${SCRIPT_DIR##*/}"
SCRIPT_NAME="${SCRIPT_NAME^}"

if [[ -t 1 ]]; then
    printf '\033]0;%s\007' "$SCRIPT_NAME"
fi

SAVED_DIR="/tumble-storage/tumble-script/_saved/deepseek-google-tech"
README_FILE="$SAVED_DIR/README.md"
KEY_FILE="$SAVED_DIR/gemini-api-key.env"

usage() {
    cat <<'EOF'
Usage: ./run.sh

Hands off an unresolved issue from DeepSeek to Google Gemini.
Reads issue context from _saved/deepseek-google-tech/README.md
and opens a new Konsole tab with gemini-cli investigating it.

The user can continue the conversation interactively inside gemini.
EOF
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

if ! command -v gemini &>/dev/null; then
    printf 'ERROR: gemini (Google CLI) not found.\nInstall: npm install -g @google/gemini-cli\n' >&2
    exit 1
fi

if ! command -v konsole &>/dev/null; then
    printf 'ERROR: konsole not found.\n' >&2
    exit 1
fi

if [[ ! -f "$README_FILE" ]]; then
    printf 'ERROR: No issue context found at %s\n' "$README_FILE" >&2
    printf 'Write the issue that DeepSeek could not solve into that file and re-run.\n' >&2
    exit 1
fi

GEMINI_API_KEY="${GEMINI_API_KEY:-}"
if [[ -f "$KEY_FILE" ]]; then
    KEY_MODE="$(stat -c '%a' "$KEY_FILE" 2>/dev/null || echo '???')"
    if (( (8#$KEY_MODE & 0077) != 0 )); then
        printf 'ERROR: API key file permissions must be 600 or stricter: %s (mode %s)\n' "$KEY_FILE" "$KEY_MODE" >&2
        exit 1
    fi
    while IFS= read -r line; do
        case "$line" in
            ''|'#'*) ;;
            GEMINI_API_KEY=*)
                if [[ -n "$GEMINI_API_KEY" ]]; then
                    printf 'ERROR: %s contains more than one GEMINI_API_KEY entry.\n' "$KEY_FILE" >&2
                    exit 1
                fi
                GEMINI_API_KEY="${line#GEMINI_API_KEY=}"
                ;;
            *)
                printf 'ERROR: %s may contain only GEMINI_API_KEY and comments.\n' "$KEY_FILE" >&2
                exit 1
                ;;
        esac
    done < "$KEY_FILE"
fi

if [[ -z "$GEMINI_API_KEY" ]]; then
    printf 'ERROR: GEMINI_API_KEY not set.\nPlace it in %s or export it.\n' "$KEY_FILE" >&2
    exit 1
fi

SAFE_KEY="$(printf '%q' "$GEMINI_API_KEY")"
README_B64="$(base64 -w0 "$README_FILE")"

LAUNCHER="$(mktemp)"
trap 'rm -f -- "$LAUNCHER"' EXIT

cat > "$LAUNCHER" << EOF
#!/usr/bin/env bash
set -euo pipefail
export GEMINI_API_KEY=$SAFE_KEY
export GEMINI_CLI_TRUST_WORKSPACE=true
TITLE="${SCRIPT_NAME^}"
if [[ -t 1 ]]; then printf '\033]0;%s\007' "\$TITLE"; fi
CONTENT=\$(echo "$README_B64" | base64 -d)
gemini -i "\$CONTENT"
EXIT_CODE=\$?
if [[ \$EXIT_CODE -eq 0 ]]; then
    printf '\nSuccess.\n'
else
    printf '\nExited with code %d.\n' \$EXIT_CODE
fi
if [[ -t 1 ]]; then
    printf 'Press any key to exit...'
    read -r -n 1 -s < /dev/tty
fi
exit \$EXIT_CODE
EOF

chmod +x "$LAUNCHER"

printf 'Opening new Konsole tab with gemini-cli investigating the issue from %s...\n' "$README_FILE"
konsole --new-tab -e "$LAUNCHER"
