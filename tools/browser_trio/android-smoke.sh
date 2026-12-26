#!/usr/bin/env bash
set -euo pipefail
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
image="system-images;android-35;google_apis;x86_64"
sudo chmod 666 /dev/kvm
sdkmanager "emulator" "$image" >/dev/null
echo no | avdmanager create avd -n atlas -k "$image" --device pixel_6
emulator -avd atlas -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect >"$RUNNER_TEMP/emulator.log" 2>&1 &
pid=$!
trap 'kill "$pid" || true' EXIT
timeout 240 adb wait-for-device
timeout 240 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1; do sleep 2; done'
adb shell input keyevent 82
mkdir -p "$RUNNER_TEMP/screens"
for file in "$RUNNER_TEMP"/native/*.apk; do
  slug=$(basename "$file" .apk)
  package="com.streamentry.${slug//-/}"
  adb install "$file"
  adb logcat -c
  adb shell monkey -p "$package" -c android.intent.category.LAUNCHER 1
  sleep 10
  adb shell pidof "$package"
  adb exec-out screencap -p > "$RUNNER_TEMP/screens/$slug.png"
  adb shell input tap 400 100
  sleep 3
  adb shell pidof "$package"
  adb logcat -d > "$RUNNER_TEMP/screens/$slug.log"
  if grep -E 'SCRIPT ERROR|FATAL EXCEPTION|E godot.*ERROR:' "$RUNNER_TEMP/screens/$slug.log"; then exit 1; fi
  adb shell am force-stop "$package"
done
