#!/bin/zsh
# Cold-start stopwatch on the iOS Simulator (QA checklist H1): builds each exported game for the
# simulator, installs it fresh, launches it and screenshots the screen every half second for
# 12 s, on the second cold start (see the warm-up below). tools/store_catalog/launch_times.py then finds the first frame that already shows the
# playable board. Godot's simulator build is x86_64 under Rosetta, slower than a real iPhone,
# so the times are an upper bound. Needs STORE_OUT and SIM_UDID (a booted iOS 18 simulator).
# Usage: tools/store_catalog/sim_launch_time.sh [slug ...]   -> $STORE_OUT/qa_launch/<slug>/t*.png
set -u
zmodload zsh/datetime
ROOT=${0:A:h:h:h}
slugs=("$@")
(( ${#slugs} )) || slugs=(${(f)"$(cd $ROOT/tools/store_catalog && python3 -c "from catalog import select; print(chr(10).join(g.slug for g in select([])))")"})
GODOT=${GODOT:-/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot}
W=$STORE_OUT/sim_launch_work; DD=$W/dd
trap 'rm -rf $W' EXIT
for s in $slugs; do
  O=$STORE_OUT/qa_launch/$s
  rm -rf $O $W; mkdir -p $O $W/xc
  if (( $(df -k /Volumes/SSD | awk 'NR==2{print $4}') < 1500000 )); then print "$s low-disk"; break; fi
  # A temporary copy exports the Xcode project only (no signing); the repo's presets stay as they are.
  rsync -a --exclude .godot $ROOT/games/$s/ $W/project/
  sed -i '' 's/^application\/export_project_only=false/application\/export_project_only=true/' $W/project/export_presets.cfg
  timeout 300 $GODOT --headless --path $W/project --editor --import --quit >$O/import.log 2>&1
  timeout 600 $GODOT --headless --path $W/project --export-release iOS $W/xc/$s.xcodeproj >$O/export.log 2>&1
  P=$(ls -d $W/xc/*.xcodeproj 2>/dev/null | head -1)
  [[ -n $P ]] || { print "$s export-failed"; continue }
  sch=${${P:t}%.xcodeproj}
  ( cd $W/xc && xcodebuild -project ${P:t} -scheme $sch -sdk iphonesimulator -configuration Release -derivedDataPath $DD \
    ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build >$O/build.log 2>&1 )
  b=$?
  APP=$(ls -d $DD/Build/Products/Release-iphonesimulator/*.app 2>/dev/null | head -1)
  if (( b != 0 )) || [[ -z $APP ]]; then print "$s build=$b"; continue; fi
  BID=$(plutil -extract CFBundleIdentifier raw $APP/Info.plist)
  xcrun simctl uninstall $SIM_UDID $BID >/dev/null 2>&1
  xcrun simctl install $SIM_UDID $APP
  # Warm-up launch: the simulator translates the x86_64 binary with Rosetta on its first run,
  # a one-time cost a real iPhone never pays. The measured launch is the second cold start.
  xcrun simctl launch $SIM_UDID $BID >/dev/null; sleep 15
  xcrun simctl terminate $SIM_UDID $BID >/dev/null 2>&1; sleep 2
  t0=$EPOCHREALTIME
  xcrun simctl launch $SIM_UDID $BID >/dev/null
  for i in {1..24}; do
    now=$EPOCHREALTIME
    xcrun simctl io $SIM_UDID screenshot --type=png $O/t$(printf %.2f $(( now - t0 ))).png >/dev/null 2>&1
    sleep 0.3
  done
  xcrun simctl terminate $SIM_UDID $BID >/dev/null 2>&1
  xcrun simctl uninstall $SIM_UDID $BID >/dev/null 2>&1
  rm -rf $W
  print "$s frames=$(ls $O/t*.png | wc -l | tr -d ' ')"
done
