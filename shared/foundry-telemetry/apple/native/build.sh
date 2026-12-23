#!/bin/zsh
# build.sh            rebuilds addon/ios/FoundryAppleNet.xcframework
# build.sh --test     builds the same source for this Mac into test/bin, allowing http to 127.0.0.1
set -euo pipefail
here=${0:A:h}; work=$(mktemp -d); trap 'rm -rf $work' EXIT
lib() { # sdk target output extra-swift-flags...
  local sdk=$1 target=$2 out=$3; shift 3
  xcrun --sdk $sdk clang -c -target $target -Os -Wall -Werror -fvisibility=hidden -o $work/c.o $here/extension.c
  xcrun --sdk $sdk swiftc -target $target -O -warnings-as-errors -parse-as-library -swift-version 5 -module-name FoundryAppleNet $@ \
    -emit-library -o $out $here/apple_net.swift $work/c.o -framework CryptoKit -framework Foundation \
    -Xlinker -install_name -Xlinker @rpath/FoundryAppleNet.framework/FoundryAppleNet
}
if [[ ${1:-} == --test ]]; then
  mkdir -p $here/../test/bin; lib macosx arm64-apple-macos13.0 $here/../test/bin/apple_net.dylib -D FOUNDRY_TEST; exit
fi
framework() { # sdk platform-name targets...
  local sdk=$1 name=$2 dir=$work/$1/FoundryAppleNet.framework; shift 2; mkdir -p $dir
  local slices=(); for t in $@; do lib $sdk $t $work/$sdk-${t%%-*}; slices+=($work/$sdk-${t%%-*}); done
  lipo -create $slices -output $dir/FoundryAppleNet
  cat > $dir/Info.plist <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>FoundryAppleNet</string>
<key>CFBundleIdentifier</key><string>com.streamentry.foundryapplenet</string>
<key>CFBundleName</key><string>FoundryAppleNet</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleSupportedPlatforms</key><array><string>$name</string></array>
<key>MinimumOSVersion</key><string>15.0</string>
</dict></plist>
PL
}
framework iphoneos iPhoneOS arm64-apple-ios15.0
framework iphonesimulator iPhoneSimulator arm64-apple-ios15.0-simulator x86_64-apple-ios15.0-simulator
out=$here/../addon/ios/FoundryAppleNet.xcframework; rm -rf $out
xcodebuild -create-xcframework -framework $work/iphoneos/FoundryAppleNet.framework -framework $work/iphonesimulator/FoundryAppleNet.framework -output $out
