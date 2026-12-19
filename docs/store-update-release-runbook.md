# Store update release runbook (Godot catalog games)

How an agent ships a new version of an existing Godot catalog game to the App Store and Google Play through the store APIs. This is the mechanical path behind the standing release authorization in `AGENTS.md` (free Godot catalog games only; Mosselora/`games/evergrove/` is excluded). Every gate in that section still applies: green headless tests and CI on the commit being shipped, a signed build from that commit, truthful screenshots and privacy answers.

## 1. Credentials (never copy them into git)

Earlier Game Foundry release sessions used these. Export them in the shell that runs the tools:

```bash
export ASC_KEY_ID=ZK6GN5NU72
export ASC_KEY_PATH=/Volumes/SSD/appstore/AuthKey_ZK6GN5NU72.p8
export ASC_ISSUER_ID=$(sed -nE 's/.*Issuer ID:[[:space:]]*([0-9a-f-]{36}).*/\1/p' /Volumes/SANDISK-Data/lumi-keys-backups/README.md | head -1)
export GOOGLE_PLAY_SA=/Volumes/SANDISK-Data/lumi-keys-backups/play-store-upload-api-8959600245071053925-267843-fc2be64002db.json
export STORE_OUT=/Volumes/SSD/game-foundry-store          # build outputs, apple_apps.json, store graphics
export GODOT=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
```

- `altool` ignores `ASC_KEY_PATH`; it looks for `AuthKey_<id>.p8` in `./private_keys`, `~/private_keys`, `~/.private_keys`, `~/.appstoreconnect/private_keys` or `$API_PRIVATE_KEYS_DIR`. Also `export API_PRIVATE_KEYS_DIR=/Volumes/SSD/appstore` before `upload_ios.sh`.
- The Android upload keystore is `~/Library/Application Support/GameFoundry/signing/puzzle-catalog-upload.jks`; `build_all.sh` reads its password from Keychain (`game-foundry-puzzle-upload-keystore`).
- `$STORE_OUT/apple_apps.json` maps each slug to its Apple ID.
- The repo's `keys-backup/` folder is git-ignored and currently empty.
- Never print key contents, the issuer ID or passwords in logs, PRs or chat. Inside the Claude Code sandbox these paths and the Apple/Google APIs are blocked; the commands need the sandbox disabled.

## 2. Check the live state first

```bash
python3 tools/store_catalog/release_status.py $STORE_OUT/apple_apps.json <slug>   # prints live state
```

- Caution: `release_status.py` rewrites `store/release-status.csv` with only the slugs you pass. For one game, copy its printed rows into the CSV by hand (or pass every slug).
- **iOS `WAITING_FOR_REVIEW` / `IN_REVIEW`:** do not swap the build. Upload the new build so it is ready, and submit it as the next version after approval (or ask the owner before withdrawing the pending review, which resets the queue).
- **iOS `READY_FOR_SALE`:** open the next version (step 4).
- **Play `APP_NOT_CREATED`:** create the app in Play Console with the browser (weekly new-app limit applies; owner ticks the declarations).

## 3. Bump the version and build

In a worktree from `origin/main`, edit `games/<slug>/export_presets.cfg`. Never reuse a build number:

```
application/short_version="1.0.2"   application/version="9"     (iOS)
version/name="1.0.2"                version/code=9               (Android)
```

Write the update's "What's New" in `games/<slug>/docs/store/en-US.json` as `apple.release_notes`: truthful, player-facing, no developer notes. Run `python3 tools/store_catalog/check_i18n.py` (0 problems). Commit, then build from that commit:

```bash
zsh tools/store_catalog/build_all.sh <slug>     # -> $STORE_OUT/<slug>/<slug>.aab and ios/<slug>.ipa
```

## 4. iOS

```bash
BUILD=9 zsh tools/store_catalog/upload_ios.sh <slug>                                     # altool upload
STORE_VERSION=1.0.2 python3 tools/store_catalog/asc_new_version.py $STORE_OUT/apple_apps.json <slug>   # only when the live version is READY_FOR_SALE
STORE_VERSION=1.0.2 python3 tools/store_catalog/i18n_store.py apple $STORE_OUT/apple_apps.json <slug>  # localized What's New (optional)
STORE_VERSION=1.0.2 python3 tools/store_catalog/asc_submit.py $STORE_OUT/apple_apps.json <slug>       # waits for VALID, attaches, submits
```

`asc_submit.py` skips apps already waiting for or in review.

## 5. Google Play

```bash
python3 tools/store_catalog/play_publish.py --status completed --version-code 9 --release-name 1.0.2 \
  --notes "<same truthful release notes>" <slug>
```

This opens one edit, refreshes the en-US listing and graphics from `$STORE_OUT/<slug>/play` and `$STORE_OUT/<slug>/shots/play`, uploads the AAB, sets the production track and commits. `--status completed` sends it to review. If the service account gets HTTP 403, the owner must grant it release permission for that app in Play Console.

## 6. Record

Update this game's rows in `store/release-status.csv` (see the caution in step 2) and commit it. Record uploaded, submitted, approved and live separately in the run log and `docs/research/decision-log.md`. An upload or a submission is not a release.

## 7. Update runlumi.app/games and ping IndexNow

Once a store state changes (a listing goes live, or a new version or size shows in the store), refresh the catalog site so its store buttons and facts match:

```bash
python3 tools/store_catalog/site_store_live.py        # public App Store / Google Play state
python3 tools/store_catalog/site.py                   # rebuild sites/puzzles/public
python3 -m unittest tools.tests.test_puzzle_site tools.tests.test_indexnow
cd sites/puzzles && npm run deploy                    # deploy, then send the changed pages to IndexNow
python3 tools/store_catalog/site_live_check.py        # live site matches the build
```

`npm run deploy` is the only deploy path: it prints the Worker version and the IndexNow status. Record both in the run log. HTTP 200 or 202 means accepted. On any other status, rerun `python3 tools/store_catalog/site_indexnow.py submit games <URL ...>`. Commit the rebuilt site in the same PR as `store/release-status.csv`.
