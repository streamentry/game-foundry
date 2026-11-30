#!/bin/zsh
# Run each exported iOS game on a notched iPhone simulator and screenshot its first screen
# (QA checklist U1 safe area, and the launch screen). Uses the Xcode project that
# build_all.sh exported to $STORE_OUT/<slug>/ios. Godot's simulator library is x86_64 only,
# so the app builds for x86_64 and needs an iOS 18.x simulator runtime (Rosetta).
# Needs: STORE_OUT, SIM_UDID (a booted notched iPhone simulator on iOS 18.x).
# Usage: tools/store_catalog/sim_qa.sh [slug ...]   -> $STORE_OUT/qa_sim/<slug>.png
set -u
ROOT=${0:A:h:h:h}
slugs=("$@")
(( ${#slugs} )) || slugs=(${(f)"$(cd $ROOT/tools/store_catalog && python3 -c "from catalog import select; print(chr(10).join(g.slug for g in select([])))")"})
OUT=$STORE_OUT/qa_sim; DD=$STORE_OUT/sim_dd; mkdir -p $OUT
for s in $slugs; do
  P=$STORE_OUT/$s/ios/$s.xcodeproj
  [[ -d $P ]] || { print "$s no-project"; continue }
  xcodebuild -project $P -scheme $s -sdk iphonesimulator -configuration Release -derivedDataPath $DD \
    ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build >$OUT/$s.build.log 2>&1
  b=$?
  APP=$DD/Build/Products/Release-iphonesimulator/$s.app
  if (( b != 0 )) || [[ ! -d $APP ]]; then print "$s build=$b"; continue; fi
  BID=$(plutil -extract CFBundleIdentifier raw $APP/Info.plist)
  xcrun simctl uninstall $SIM_UDID $BID >/dev/null 2>&1
  xcrun simctl install $SIM_UDID $APP && xcrun simctl launch $SIM_UDID $BID >/dev/null
  sleep 28
  xcrun simctl io $SIM_UDID screenshot $OUT/$s.png >/dev/null 2>&1
  xcrun simctl terminate $SIM_UDID $BID >/dev/null 2>&1
  xcrun simctl uninstall $SIM_UDID $BID >/dev/null 2>&1
  rm -rf $DD
  print "$s build=0 shot=$([[ -f $OUT/$s.png ]] && echo y || echo n)"
done
