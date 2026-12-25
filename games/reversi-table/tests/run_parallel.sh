#!/usr/bin/env bash
# Runs every tests/test_*.gd at the same time, each with its own HOME (so its own user://).
# Same checks as tools/run_game_tests.sh, which runs them one after another.
# Usage: games/reversi-table/tests/run_parallel.sh   (set GODOT to override the binary)
set -u
GODOT="${GODOT:-/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot}"
game="$(cd "$(dirname "$0")/.." && pwd)"
logs="$(mktemp -d "${TMPDIR:-/tmp}/reversi-table.XXXX")"
mkdir -p "$logs/home"
HOME="$logs/home" "$GODOT" --headless --path "$game" --editor --import --quit >"$logs/import.log" 2>&1 || { echo "IMPORT FAILED"; tail -20 "$logs/import.log"; exit 2; }
if grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script' "$logs/import.log"; then
  grep -E 'SCRIPT ERROR|Parse Error|Failed to load script' -A2 "$logs/import.log" | head -30
fi
one() {
  local name; name="$(basename "$1" .gd)"
  mkdir -p "$logs/$name"
  if HOME="$logs/$name" timeout 600 "$GODOT" --headless --path "$game" --script "res://tests/$name.gd" >"$logs/$name.log" 2>&1 \
     && ! grep -qE 'SCRIPT ERROR|Parse Error' "$logs/$name.log"; then
    echo "PASS $name: $(grep -E 'checks' "$logs/$name.log" | tail -1)"
  else
    echo "FAIL $name (log: $logs/$name.log)"; grep -E 'FAIL|ERROR' -A1 "$logs/$name.log" | head -12
  fi
}
for t in "$game"/tests/test_*.gd; do one "$t" >"$logs/$(basename "$t" .gd).result" 2>&1 & done
wait
cat "$logs"/*.result | tee "$logs/results"
echo "SUMMARY: $(grep -c '^PASS' "$logs/results")/$(ls "$game"/tests/test_*.gd | wc -l | tr -d ' ') passed (logs: $logs)"
! grep -q '^FAIL' "$logs/results"
