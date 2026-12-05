# Publishing a Godot catalog game with the store APIs

How an agent ships an update of a Godot catalog game to the App Store and Google Play
without the web consoles. This is the mechanical path under the **standing release
authorization** in `AGENTS.md` (free Godot catalog games only; Mosselora is excluded). Every
gate in that section still applies: green tests and CI on the shipped commit, screenshots from
the real build, truthful privacy answers, Apple 4.3 distinctness, the Play weekly new-app limit.
Store policy, listings and declarations are covered in
[store-publishing-workflow.md](store-publishing-workflow.md).

## 1. Credentials (never in git)

The scripts in `tools/store_catalog/` read credentials only from the environment:

| Variable | What it is |
| --- | --- |
| `ASC_KEY_ID` | App Store Connect API key ID |
| `ASC_ISSUER_ID` | App Store Connect issuer ID |
| `ASC_KEY_PATH` | Absolute path to the `AuthKey_<id>.p8` file (kept in `~/.appstoreconnect/private_keys/`) |
| `GOOGLE_PLAY_SA` | Absolute path to the Google Play service-account JSON |

They live in **`.env.store` at the repo root of the main checkout**
(`/Volumes/SANDISK-Data/game-foundry/.env.store`, mode 600). It is ignored by the `.env.*`
rule in `.gitignore`; check with `git check-ignore -v .env.store`. Never commit it, print its
values, or copy it into a worktree. Load it per command:

```bash
set -a; . /Volumes/SANDISK-Data/game-foundry/.env.store; set +a
```

Other settings:

- The Android upload keystore is at `~/Library/Application Support/GameFoundry/signing/puzzle-catalog-upload.jks`.
  Its password is in the Keychain (`game-foundry-puzzle-upload-keystore`); `build_all.sh` reads it.
- `GODOT=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`
- `STORE_OUT=/Volumes/SSD/game-foundry-store` holds builds, upload stamps, logs and `apple_apps.json`.

Network calls to GitHub, Apple and Google fail TLS inside the Bash sandbox. Run them with the
sandbox off.

## 2. Check the live state first

Read the live state before you bump or upload anything. `store/release-status.csv` can be stale.

```bash
cd tools/store_catalog
python3 - <<'EOF'
import asc_client as asc
app = "<apple_id>"   # games/<slug>/docs/store/en-US.json release_decisions.apple_id
for v in asc.get(f"/v1/apps/{app}/appStoreVersions?limit=10")["data"]:
    a = v["attributes"]; print(a["versionString"], a["appStoreState"])
for b in asc.get(f"/v1/builds?filter[app]={app}&limit=5&sort=-uploadedDate")["data"]:
    print("build", b["attributes"]["version"], b["attributes"]["processingState"])
EOF
```

For Play, opening an edit tells you whether the app exists. A 404 "Package not found" means
the app was never created (see §6):

```bash
python3 -c "import play_client as p; e=p.call('POST', f'{p.BASE}/<package>/edits', {}); print('exists'); p.call('DELETE', f'{p.BASE}/<package>/edits/'+e['id'])"
```

**First review still pending:** if the app's first version is `WAITING_FOR_REVIEW` or
`IN_REVIEW`, upload the new build but **do not submit it**. Replacing the build cancels the
pending review and puts the app back at the end of the queue. Submit the update after
approval.

## 3. Bump the version and build from a commit

1. In `games/<slug>/export_presets.cfg`, raise both version strings
   (`application/short_version`, `version/name`) and both build numbers
   (`application/version`, `version/code`). Never reuse a build number. The catalog uses the
   same number for both stores.
2. In `games/<slug>/docs/store/en-US.json`, set `apple.release_notes` (the "What's New" text,
   truthful to the build) and `release_decisions.version_name` / `version_code`.
3. Run `python3 tools/store_catalog/check_i18n.py`. It must report 0 problems.
4. Commit, then build from that commit:

```bash
export GODOT=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot STORE_OUT=/Volumes/SSD/game-foundry-store
zsh tools/store_catalog/build_all.sh <slug>      # expect: android=0 ios=0 aab=y ipa=y
```

5. Verify the IPA. A clean export log does not prove the bundle is right:

```bash
unzip -q $STORE_OUT/<slug>/ios/<slug>.ipa 'Payload/*.app/Info.plist' -d $TMPDIR/ipa
plutil -extract CFBundleShortVersionString raw $TMPDIR/ipa/Payload/*.app/Info.plist
plutil -extract CFBundleVersion raw $TMPDIR/ipa/Payload/*.app/Info.plist
```

## 4. App Store

```bash
set -a; . /Volumes/SANDISK-Data/game-foundry/.env.store; set +a
export STORE_OUT=/Volumes/SSD/game-foundry-store BUILD=<build>
zsh tools/store_catalog/upload_ios.sh <slug>                  # altool; expect UPLOAD SUCCEEDED
cd tools/store_catalog
STORE_VERSION=<x.y.z> python3 asc_new_version.py $STORE_OUT/apple_apps.json <slug>   # opens the version, sets What's New
STORE_VERSION=<x.y.z> python3 asc_submit.py $STORE_OUT/apple_apps.json <slug>        # waits for VALID, attaches, submits
```

`upload_ios.sh` writes `$STORE_OUT/<slug>/ios.uploaded.<build>` and skips a build it has
already uploaded. Export compliance comes from `ITSAppUsesNonExemptEncryption=false` in the
IPA. Release type is `AFTER_APPROVAL`. Read the state back afterwards with the snippet in §2.

## 5. Google Play (app already created)

```bash
set -a; . /Volumes/SANDISK-Data/game-foundry/.env.store; set +a
cd tools/store_catalog
python3 play_publish.py --status completed <slug>   # listing, graphics, AAB, production release, commit
```

Use `--status draft` to stage a release without sending it to review. Managed publishing is
off, so a committed `completed` release goes to review and then goes live.

## 6. Things the API cannot do

- **Create a Play app.** Use Play Console in the browser with the copy in `docs/store/`, the
  package from `export_presets.cfg`, and free pricing. Play limits how many new apps can be
  created per week. The create form's policy, export-law and trader declarations are the
  account owner's to tick. For trader status, reuse the recorded owner answer.
- **Passwords, 2FA codes, CAPTCHAs, new agreements and legal attestations.** These stop the
  run and go to the owner.

## 7. Record it

Update the game's rows in `store/release-status.csv`: `game, platform, store_id, version,
build, state, release_setting, next_step, checked`. Record each store state separately
(uploaded, submitted, waiting for review, approved, live), and never call an upload a release.
Add a note to the run log and a line to `docs/research/decision-log.md`, then merge them
through a PR.
