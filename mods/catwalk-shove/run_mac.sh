#!/usr/bin/env bash
set -euo pipefail

MOD_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$MOD_DIR/../.." && pwd)"
GODOT="$REPO_ROOT/.agent/mod-dev/tools/Godot.app/Contents/MacOS/Godot"

if [ ! -x "$GODOT" ]; then
  echo "ERROR: macOS Godot 4.5.2 binary not found at $GODOT" >&2
  exit 1
fi

if [ -z "${MP_PCK_PATH:-}" ] && [ -r "$HOME/Downloads/Machine Party.pck" ]; then
  export MP_PCK_PATH="$HOME/Downloads/Machine Party.pck"
fi
if [ ! -r "${MP_PCK_PATH:-}" ]; then
  echo "Preview uses fallback assets. Set MP_PCK_PATH to a readable Machine Party.pck for the original visuals." >&2
fi

MODE="${1:-play}"
shift || true
case "$MODE" in
  --self-test)
    exec "$GODOT" --headless --path "$MOD_DIR" -- --self-test "$@"
    ;;
  --smoke-test)
    exec "$GODOT" --headless --path "$MOD_DIR" -- --smoke-test "$@"
    ;;
  --screenshot)
    OUT="${1:-$REPO_ROOT/.agent/mod-dev/dist/catwalk_shove_preview.png}"
    if [ $# -gt 0 ]; then
      shift
    fi
    case "$OUT" in
      /*) ;;
      *) OUT="$(pwd)/$OUT" ;;
    esac
    exec "$GODOT" --path "$MOD_DIR" --windowed --resolution 1280x720 -- "--capture-screenshot=$OUT" "$@"
    ;;
  play|"")
    exec "$GODOT" --path "$MOD_DIR" -- "$@"
    ;;
  --players=*|--teams=*|--per-team=*|--scene=*|--locale=*)
    exec "$GODOT" --path "$MOD_DIR" -- "$MODE" "$@"
    ;;
  *)
    echo "Usage: $0 [play | --self-test | --smoke-test | --screenshot <output.png>] [--players=2..8] [--teams=2..4] [--per-team=1..4] [--scene=4p|8p|team|climax] [--locale=zh_CN|en|zh_TW]" >&2
    exit 2
    ;;
esac
