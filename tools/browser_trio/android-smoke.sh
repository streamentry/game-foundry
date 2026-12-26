#!/usr/bin/env bash
set -euo pipefail
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
export ANDROID_USER_HOME="$HOME/.android"
export ANDROID_AVD_HOME="$ANDROID_USER_HOME/avd"
mkdir -p "$ANDROID_AVD_HOME"
image="system-images;android-35;google_apis;x86_64"
sudo chmod 666 /dev/kvm
sdkmanager "emulator" "$image" >/dev/null
echo no | avdmanager create avd -n atlas -k "$image" --device pixel_2
avdmanager list avd
emulator -list-avds | grep -Fx atlas
adb start-server
df -h /
emulator -accel-check
emulator -avd atlas -no-window -no-audio -no-boot-anim -no-snapshot -gpu host -memory 2048 -cores 2 -partition-size 2048 >"$RUNNER_TEMP/emulator.log" 2>&1 &
pid=$!
trap 'tail -40 "$RUNNER_TEMP/emulator.log"; kill "$pid" || true' EXIT
for i in {1..120}; do
  if ! kill -0 "$pid"; then cat "$RUNNER_TEMP/emulator.log"; exit 1; fi
  if adb get-state 2>/dev/null | grep -q device; then break; fi
  sleep 2
done
adb get-state || { cat "$RUNNER_TEMP/emulator.log"; exit 1; }
timeout 240 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1; do sleep 2; done'
adb shell input keyevent 82
adb shell wm size 720x1440
adb shell wm density 280
adb shell dumpsys SurfaceFlinger | grep -i GLES || true
test "$(find "$RUNNER_TEMP/native" -name '*.apk' | wc -l)" -eq 4
failed=0
mkdir -p "$RUNNER_TEMP/screens"
for file in "$RUNNER_TEMP"/native/*.apk; do
  slug=$(basename "$file" .apk)
  package="com.streamentry.${slug//-/}"
  adb install "$file"
  adb logcat -c
  adb shell monkey -p "$package" -c android.intent.category.LAUNCHER 1
  sleep 15
  adb shell pidof "$package"
  adb exec-out screencap -p > "$RUNNER_TEMP/screens/$slug.png"
  adb shell input tap 400 100
  sleep 3
  adb shell pidof "$package"
  adb logcat -d > "$RUNNER_TEMP/screens/$slug.log"
  if grep -E 'SCRIPT ERROR|FATAL EXCEPTION|E godot.*ERROR:' "$RUNNER_TEMP/screens/$slug.log"; then
    grep -i -A3 'program linking failed' "$RUNNER_TEMP/screens/$slug.log" | head -12 || true
    failed=1
  fi
  adb shell am force-stop "$package"
done
exit "$failed"
