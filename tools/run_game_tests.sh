#!/usr/bin/env bash
# Usage: tools/run_game_tests.sh <path-to-game-dir>   (set GODOT=/path/to/Godot to override)
# Imports the Godot project headlessly, then runs every tests/test_*.gd script.
# Prints PASS/FAIL per script and exits non-zero if any script fails.
set -u
GODOT="${GODOT:-/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot}"
game="${1:?game dir required}"
# macOS ends TMPDIR with a slash. A HOME with "//" in it makes Godot open the project folder as
# user://, so tests would neither find nor clear their saves.
tmp="${TMPDIR:-/tmp}"
log_dir="$(mktemp -d "${tmp%/}/gametests.XXXX")"
# Fresh HOME per suite run: user:// lives under $HOME, so this isolates save files
# from earlier runs and from other checkouts of a game with the same project name.
export HOME="$log_dir/home"; mkdir -p "$HOME"

if ! "$GODOT" --headless --path "$game" --editor --import --quit >"$log_dir/import.log" 2>&1; then
  echo "IMPORT FAILED (log: $log_dir/import.log)"; tail -20 "$log_dir/import.log"; exit 2
fi
if grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script' "$log_dir/import.log"; then
  echo "IMPORT HAS SCRIPT ERRORS (log: $log_dir/import.log)"
  grep -E 'SCRIPT ERROR|Parse Error|Failed to load script' -A2 "$log_dir/import.log" | head -30
fi

fail=0; total=0
for t in "$game"/tests/test_*.gd; do
  name="$(basename "$t")"; total=$((total + 1))
  if timeout 600 "$GODOT" --headless --path "$game" --script "res://tests/$name" >"$log_dir/$name.log" 2>&1 \
     && ! grep -qE 'SCRIPT ERROR|Parse Error' "$log_dir/$name.log"; then
    echo "PASS $name"
  else
    echo "FAIL $name (log: $log_dir/$name.log)"; grep -E 'FAIL|ERROR' "$log_dir/$name.log" | head -8
    fail=$((fail + 1))
  fi
done
echo "SUMMARY $game: $((total - fail))/$total passed (logs: $log_dir)"
[ "$fail" -eq 0 ]
