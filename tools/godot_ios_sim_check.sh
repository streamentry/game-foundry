#!/bin/zsh
# iOS Simulator smoke check for one standalone Godot game in games/<slug>.
#
#   tools/godot_ios_sim_check.sh <slug> [moves]
#
# Copies the project to /Volumes/SSD, exports the "iOS" preset (debug), builds
# for the simulator with signing disabled, installs on a dedicated simulator,
# launches with QA_AUTOPLAY=<moves> (the game's debug-only autoplay hook makes
# that many changing moves through its touch path and prints
# "QA_AUTOPLAY_DONE moves=N" and writes user://qa_autoplay_done.txt), then saves a screenshot to
# games/<slug>/docs/screenshots/ios-sim.png. Build files stay on the SSD and are
# deleted afterwards (even on failure). The copied preset gets a placeholder team ID only so the
# exporter runs; nothing is signed and the repo's presets are not modified.
# Godot 4.7.2's simulator slice is x86_64-only, so the app is built for x86_64
# and runs under Rosetta on an iOS 18.5 simulator (iOS 26 refuses x86_64 apps).
set -euo pipefail

slug=${1:?usage: godot_ios_sim_check.sh <slug> [moves]}
moves=${2:-20}
repo=${0:A:h:h}
godot=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
# Build files never go on the system disk: they live on the SSD and are
# removed on every exit (a build needs about 0.9 GB while it runs). Builds made
# on other volumes installed but were refused at launch (EPERM), so stay here.
root=/Volumes/SSD/merge-grid-sim
if (( $(df -k /Volumes/SSD | awk 'NR==2{print $4}') < 950000 )); then
  echo "SIM_FAIL under 0.95 GB free on /Volumes/SSD; free space first"; exit 1
fi
work=$root/$slug
trap 'rm -rf $work/xc $work/dd $work/project' EXIT
device_name="Merge Grid QA iPhone iOS18"
device_type="com.apple.CoreSimulator.SimDeviceType.iPhone-16e"
runtime="com.apple.CoreSimulator.SimRuntime.iOS-18-5"

[[ -f $repo/games/$slug/project.godot ]] || { echo "SIM_FAIL no project for $slug"; exit 1; }
rm -rf $work && mkdir -p $work
rsync -a --exclude .godot --exclude docs/screenshots $repo/games/$slug/ $work/project/

# Placeholder team ID in the temporary copy only (exporter requires a value).
sed -i '' 's/^application\/app_store_team_id=""/application\/app_store_team_id="QAPLACEHLD"/' $work/project/export_presets.cfg
# Export the Xcode project only; never let Godot attempt a signed archive.
sed -i '' 's/^application\/export_project_only=false/application\/export_project_only=true/' $work/project/export_presets.cfg
bundle=$(awk -F'"' '/\[preset\.[0-9]+\]/{p=0} /^platform="iOS"/{p=1} p && /^application\/bundle_identifier=/{print $2; exit}' $work/project/export_presets.cfg)
[[ -n $bundle ]] || { echo "SIM_FAIL no iOS bundle identifier"; exit 1; }

timeout 180 $godot --headless --path $work/project --editor --import --quit > $work/import.log 2>&1 || true
mkdir -p $work/xc
if ! timeout 600 $godot --headless --path $work/project --export-debug "iOS" $work/xc/$slug.xcodeproj > $work/export.log 2>&1; then
  echo "SIM_FAIL export (see $work/export.log)"; tail -20 $work/export.log; exit 1
fi
scheme=$(ls $work/xc | sed -n 's/\.xcodeproj$//p' | head -1)
( cd $work/xc && timeout 1200 xcodebuild -project $scheme.xcodeproj -scheme $scheme -configuration Debug \
    -sdk iphonesimulator -destination "generic/platform=iOS Simulator" -derivedDataPath $work/dd \
    CODE_SIGNING_ALLOWED=NO ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO build > $work/xcodebuild.log 2>&1 ) || {
  echo "SIM_FAIL xcodebuild (see $work/xcodebuild.log)"; grep -E "error:|BUILD FAILED" $work/xcodebuild.log | head -20; exit 1; }
app=$(ls -d $work/dd/Build/Products/Debug-iphonesimulator/*.app | head -1)
[[ -f $app/Info.plist ]] || { echo "SIM_FAIL app bundle has no Info.plist: $app"; exit 1; }

udid=$(xcrun simctl list devices available | grep -F "$device_name (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/' || true)
if [[ -z $udid ]]; then udid=$(xcrun simctl create "$device_name" "$device_type" "$runtime"); fi
xcrun simctl boot $udid 2>/dev/null || true
xcrun simctl bootstatus $udid -b > /dev/null
xcrun simctl uninstall $udid $bundle 2>/dev/null || true
xcrun simctl install $udid $app
log=$work/app.log
SIMCTL_CHILD_QA_AUTOPLAY=$moves xcrun simctl launch --terminate-running-process --stdout=$log --stderr=$log $udid $bundle > /dev/null
# Godot's print() does not reach the simulator's stdout or unified log, so the
# autoplay hook also writes user://qa_autoplay_done.txt (the app's Documents).
container=$(xcrun simctl get_app_container $udid $bundle data)
marker=$container/Documents/qa_autoplay_done.txt
rm -f $marker
for i in {1..120}; do
  [[ -s $marker ]] && break
  sleep 1
done
sleep 1
out=$repo/games/$slug/docs/screenshots
mkdir -p $out
xcrun simctl io $udid screenshot --type=png $out/ios-sim.png > /dev/null 2>&1
done_line=$( [[ -s $marker ]] && print -r -- "QA_AUTOPLAY_DONE $(cat $marker)" || true )
xcrun simctl terminate $udid $bundle 2>/dev/null || true
xcrun simctl uninstall $udid $bundle 2>/dev/null || true
cp $log $out/ios-sim.log 2>/dev/null || true
rm -rf $work/xc $work/dd $work/project
if [[ -z $done_line ]]; then
  echo "SIM_FAIL autoplay never finished (log: $out/ios-sim.log)"; tail -20 $out/ios-sim.log; exit 1
fi
echo "SIM_OK $slug $bundle $done_line screenshot=$out/ios-sim.png"
