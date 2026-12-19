#!/bin/zsh
# Build signed iOS IPA and Android AAB for each catalog game.
# Needs: GODOT, STORE_OUT, and the puzzle upload keystore password in Keychain.
# Telemetry (AGENTS.md: every game ships it): set TELEMETRY_ENDPOINT, TELEMETRY_KEY and optional
# TELEMETRY_KID (the GitHub Actions secrets of the same names), or keep a git-ignored games/<slug>/telemetry.cfg.
# Each export writes the config, ships it inside the package and deletes it afterwards. Set
# ALLOW_DARK_BUILD=1 to build without telemetry on purpose (the game then sends and stores nothing).
# Usage: tools/store_catalog/build_all.sh [slug ...]
set -u
ROOT=${0:A:h:h:h}
KS="$HOME/Library/Application Support/GameFoundry/signing/puzzle-catalog-upload.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KS"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=puzzle-upload
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(security find-generic-password -a game-foundry -s game-foundry-puzzle-upload-keystore -w)
slugs=("$@")
if (( ${#slugs} == 0 )); then
  slugs=(${(f)"$(cd $ROOT/tools/store_catalog && python3 -c "from catalog import select; print(chr(10).join(g.slug for g in select([])))")"})
fi
python3 $ROOT/tools/telemetry_config.py --verify-env || exit 1
for s in $slugs; do
  G=$ROOT/games/$s; O=$STORE_OUT/$s; mkdir -p $O/ios
  staged=0
  if [[ -n "${TELEMETRY_KEY:-}${FOUNDRY_TELEMETRY_KEY:-}" ]]; then
    python3 $ROOT/tools/telemetry_config.py $s >/dev/null || { print -r -- "$s telemetry config failed"; continue; }
    staged=1
  elif [[ ! -f $G/telemetry.cfg && "${ALLOW_DARK_BUILD:-0}" != 1 ]]; then
    print -r -- "$s skipped: no telemetry config (set TELEMETRY_* or ALLOW_DARK_BUILD=1)"; continue
  fi
  $GODOT --headless --path $G --editor --import --quit >$O/import.log 2>&1
  $GODOT --headless --path $G --install-android-build-template --export-release Android $O/$s.aab >$O/android.log 2>&1
  a=$?
  $GODOT --headless --path $G --export-release iOS $O/ios/$s.ipa >$O/ios.log 2>&1
  i=$?
  (( staged )) && python3 $ROOT/tools/telemetry_config.py $s --remove >/dev/null
  print -r -- "$s android=$a ios=$i aab=$([[ -f $O/$s.aab ]] && echo y || echo n) ipa=$([[ -f $O/ios/$s.ipa ]] && echo y || echo n)"
done
