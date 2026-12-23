#!/bin/zsh
# Rebuilds native/foundry_review/ios/FoundryReview.xcframework from foundry_review.m.
# Run after editing the source, then tools/sync_foundry_kit.py --review <slug>. Needs Xcode.
set -euo pipefail
here=${0:A:h}; out=$here/../foundry_review/ios/FoundryReview.xcframework; work=$(mktemp -d)
trap 'rm -rf $work' EXIT
build() { # sdk, target triples...
  local sdk=$1 dir=$work/$1/FoundryReview.framework; shift
  mkdir -p $dir
  local slices=()
  for t in $@; do
    xcrun --sdk $sdk clang -dynamiclib -target $t -Os -Wall -Werror -Wno-deprecated-declarations -fobjc-arc -fvisibility=hidden \
      -framework Foundation -framework UIKit -framework StoreKit -install_name @rpath/FoundryReview.framework/FoundryReview \
      -o $work/$sdk-${t%%-*} $here/foundry_review.m
    slices+=($work/$sdk-${t%%-*})
  done
  lipo -create $slices -output $dir/FoundryReview
  local platform=iPhoneOS; [[ $sdk == iphonesimulator ]] && platform=iPhoneSimulator
  cat > $dir/Info.plist <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>FoundryReview</string>
<key>CFBundleIdentifier</key><string>com.streamentry.foundryreview</string>
<key>CFBundleName</key><string>FoundryReview</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleSupportedPlatforms</key><array><string>$platform</string></array>
<key>MinimumOSVersion</key><string>14.0</string>
</dict></plist>
PL
}
build iphoneos arm64-apple-ios14.0
build iphonesimulator arm64-apple-ios14.0-simulator x86_64-apple-ios14.0-simulator
rm -rf $out
xcodebuild -create-xcframework -framework $work/iphoneos/FoundryReview.framework -framework $work/iphonesimulator/FoundryReview.framework -output $out
