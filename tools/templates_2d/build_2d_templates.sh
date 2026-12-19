#!/usr/bin/env bash
# Reproducible builder for stripped 2D-only Godot 4.7.2 release export templates.
# Run on macOS (for iOS + Android) or Linux (for Android) with scons + Xcode / Android NDK installed.
#
# Usage:
#   bash tools/templates_2d/build_2d_templates.sh ios     # macOS + Xcode required
#   bash tools/templates_2d/build_2d_templates.sh android # ANDROID_HOME + NDK 29.0.14206865 required
set -euo pipefail

GODOT_TAG="4.7.2-stable"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROFILE="${SCRIPT_DIR}/custom_2d.py"
WORK_DIR="${GODOT_SRC_DIR:-/tmp/godot-${GODOT_TAG}}"
OUT_DIR="${TEMPLATE_OUT_DIR:-${SCRIPT_DIR}/out/${GODOT_TAG}}"
TARGET_PLATFORM="${1:-}"

if [[ "${TARGET_PLATFORM}" != "ios" && "${TARGET_PLATFORM}" != "android" ]]; then
  echo "Usage: bash tools/templates_2d/build_2d_templates.sh <ios|android>" >&2
  exit 2
fi

command -v scons >/dev/null 2>&1 || { echo "ERROR: scons not found in PATH" >&2; exit 1; }
mkdir -p "${OUT_DIR}"

if [[ ! -d "${WORK_DIR}/.git" ]]; then
  git clone --depth 1 --branch "${GODOT_TAG}" https://github.com/godotengine/godot.git "${WORK_DIR}"
fi

cd "${WORK_DIR}"
if [[ "${TARGET_PLATFORM}" == "ios" ]]; then
  scons platform=ios arch=arm64 profile="${PROFILE}" -j"$(sysctl -n hw.ncpu 2>/dev/null || nproc)"
  cp -f bin/libgodot.ios.template_release.arm64.a "${OUT_DIR}/"
else
  scons platform=android arch=arm64 profile="${PROFILE}" -j"$(nproc 2>/dev/null || sysctl -n hw.ncpu)"
  scons platform=android arch=arm32 profile="${PROFILE}" generate_apk=yes -j"$(nproc 2>/dev/null || sysctl -n hw.ncpu)"
  cp -f bin/android_release.apk "${OUT_DIR}/android_2d_release.apk"
fi

(cd "${OUT_DIR}" && shasum -a 256 * > SHA256SUMS.txt 2>/dev/null || sha256sum * > SHA256SUMS.txt)
echo "Built stripped 2D ${TARGET_PLATFORM} template in ${OUT_DIR}"
echo "Verify on 3 representative titles (card, grid, spatial) on physical devices before rollout."
