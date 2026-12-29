#!/bin/bash
set -eu
config="$HOME/.config/claude-touch/provider"
case "${1:-}" in
  codex|claude)
    mkdir -p "$(dirname "$config")"
    printf '%s\n' "$1" > "$config"
    echo "Selected $1"
    ;;
  '') cat "$config" 2>/dev/null || echo codex ;;
  *) echo 'Usage: bash scripts/provider.sh [codex|claude]' >&2; exit 1 ;;
esac
