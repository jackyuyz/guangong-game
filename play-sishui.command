#!/bin/zsh
set -e
SISHUI_ROOT="$(cd -- "$(dirname -- "$0")" && pwd)"
cd -- "$SISHUI_ROOT"
python3 tools/sishui_prototype.py --export --serve --open
