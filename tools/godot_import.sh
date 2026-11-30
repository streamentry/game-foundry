#!/usr/bin/env bash
# Headless Godot import for CI.
#
# Godot 4.7.2 sometimes aborts (exit 134, "Aborted (core dumped)") while shutting
# down after an import has finished; reruns pass. Seen on 2026-11-30 in Skyline
# Steps, Good Eye, Kakuro Compass and Bridge Isles, including on main. Such an
# import is retried once. Any other failure, a timeout, or a second abort fails.
#
# Usage: tools/godot_import.sh <project-dir> [timeout, e.g. 90s]
# Env:   GODOT  engine binary (default: godot)
set -uo pipefail

project=${1:?usage: tools/godot_import.sh <project-dir> [timeout]}
limit=${2:-}
godot_bin=${GODOT:-godot}

import_once() {
  if [[ -n $limit ]]; then
    timeout "$limit" "$godot_bin" --headless --path "$project" --editor --import --quit
  else
    "$godot_bin" --headless --path "$project" --editor --import --quit
  fi
}

for attempt in 1 2; do
  import_once
  code=$?
  if [[ $code -eq 0 ]]; then
    exit 0
  fi
  if [[ $code -eq 134 && $attempt -eq 1 ]]; then
    echo "::warning::Godot aborted (exit 134) after importing $project; retrying once"
    continue
  fi
  exit "$code"
done
