#!/usr/bin/env zsh -i
# Generate one icon concept per slug via Codex built-in image_gen (ChatGPT auth, no API key).
# Usage: zsh -i tools/brand/gen_icons.sh <version> [slug ...]
cd "${0:A:h}/../.."
ver=$1; shift
for slug in "$@"; do
  key=$slug; [ $ver != v1 ] && python3 -c "import json,sys;sys.exit(0 if sys.argv[1] in json.load(open('tools/brand/icon_prompts.json')) else 1)" "$slug@$ver" && key="$slug@$ver"; prompt=$(python3 -c "import json,sys;print(json.load(open('tools/brand/icon_prompts.json'))[sys.argv[1]])" $key)
  mkdir -p store/assets/$slug/concepts
  out=store/assets/$slug/concepts/icon-$ver.png
  [ -f $out ] && { echo "exists $out"; continue; }
  codex exec --skip-git-repo-check -s workspace-write -C $PWD "Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE square 1024x1024 mobile app icon, then copy the final PNG to $out and reply with only that path. Do not modify any other file.

Brief: $prompt
Rules: full-bleed square artwork, NO rounded corners, NO transparency, NO words or extra text, no UI chrome, no device mockup, generous margins so the motif reads at 60 px, premium Apple-Design-Award-level polish." >/dev/null 2>&1
  [ -f $out ] && echo "ok $out" || echo "FAILED $slug"
done
