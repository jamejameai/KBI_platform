#!/usr/bin/env bash
# ==============================================================================
# ANGKOR (អង្គរ) — Mobile Simulator Launcher
# ==============================================================================
# Usage:
#   ./scripts/run-simulator.sh customer ios
#   ./scripts/run-simulator.sh driver ios
#   ./scripts/run-simulator.sh customer android
#   ./scripts/run-simulator.sh driver android
# ==============================================================================

set -euo pipefail

APP="${1:-customer}"
PLATFORM="${2:-ios}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "========================================================================"
echo " ANGKOR Mobile Simulator Launcher"
echo " Target App:      ${APP}"
echo " Target Platform: ${PLATFORM}"
echo "========================================================================"

if [ "$APP" = "driver" ]; then
  APP_DIR="${ROOT_DIR}/apps/driver_app"
else
  APP_DIR="${ROOT_DIR}/apps/customer_app"
fi

if [ "$PLATFORM" = "ios" ]; then
  echo "-> Launching iOS Simulator GUI..."
  open -b com.apple.dt.Devices 2>/dev/null || open -a Simulator 2>/dev/null || true
  
  echo "-> Ensuring iOS simulator is booted..."
  xcrun simctl boot "iPhone 17" 2>/dev/null || true
  
  echo "-> Starting Flutter on iOS Simulator..."
  cd "${APP_DIR}"
  flutter run -d ios
elif [ "$PLATFORM" = "android" ]; then
  echo "-> Launching Android Emulator (Pixel_10a)..."
  flutter emulators --launch Pixel_10a 2>/dev/null || /Users/macbook/Library/Android/sdk/emulator/emulator -avd Pixel_10a 2>/dev/null || true
  
  echo "-> Waiting 5 seconds for Android emulator to initialize..."
  sleep 5
  
  echo "-> Starting Flutter on Android..."
  cd "${APP_DIR}"
  flutter run -d android
else
  echo "Unknown platform: ${PLATFORM}. Use 'ios' or 'android'."
  exit 1
fi

