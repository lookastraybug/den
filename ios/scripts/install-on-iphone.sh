#!/bin/bash
set -euo pipefail

IOS_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE_ID="${DEN_DEVICE_ID:-}"
TEAM_ID="${DEN_TEAM_ID:-}"
BUILD_DIR="${DEN_DEVICE_BUILD_DIR:-$IOS_DIR/.device-build}"
APP_PATH="$BUILD_DIR/Build/Products/Debug-iphoneos/Den.app"
CHECK_ONLY=false
LAUNCH=true

usage() {
  cat <<'USAGE'
Usage: ./ios/scripts/install-on-iphone.sh [--check] [--no-launch]

Builds, signs, and installs den on the paired iPhone. After the first USB
pairing, Xcode/CoreDevice can perform the install over the local Wi-Fi network.

Options:
  --check       Verify that the configured iPhone is currently reachable.
  --no-launch   Install the app without launching it.

Environment (DEN_DEVICE_ID and DEN_TEAM_ID are required to install):
  DEN_DEVICE_ID          iPhone UDID, serial number, name, or DNS name
  DEN_TEAM_ID            Apple development team ID
  DEN_DEVICE_BUILD_DIR   Derived-data directory
USAGE
}

while (($#)); do
  case "$1" in
    --check)
      CHECK_ONLY=true
      ;;
    --no-launch)
      LAUNCH=false
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

if [[ -z "$DEVICE_ID" ]]; then
  echo "Set DEN_DEVICE_ID to your iPhone's device ID first." >&2
  exit 1
fi
if [[ -z "$TEAM_ID" ]] && ! "$CHECK_ONLY"; then
  echo "Set DEN_TEAM_ID to your Apple development team ID first." >&2
  exit 1
fi

for tool in xcodegen xcodebuild xcrun; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "Required tool is missing: $tool" >&2
    exit 1
  fi
done

if "$CHECK_ONLY"; then
  echo "Looking for the configured iPhone ($DEVICE_ID)..."
  if ! DEVICE_LIST="$(xcrun devicectl list devices --search "$DEVICE_ID" --timeout 20 2>&1)"; then
    echo "$DEVICE_LIST" >&2
    echo >&2
    echo "CoreDevice could not reach the iPhone." >&2
    echo "Unlock it, keep it on the same Wi-Fi network as this Mac, and make sure" >&2
    echo "it has been paired once by USB with Developer Mode enabled." >&2
    exit 1
  fi
  echo "$DEVICE_LIST"
  case "$DEVICE_LIST" in
    *"$DEVICE_ID"*unavailable*)
      echo >&2
      echo "The configured iPhone is paired, but it is currently unavailable." >&2
      echo "Unlock it and keep it on the same Wi-Fi network as this Mac, or attach USB." >&2
      exit 1
      ;;
    *"$DEVICE_ID"*connected*|*"$DEVICE_ID"*available*) ;;
    *)
      echo >&2
      echo "The configured iPhone is not currently visible to CoreDevice." >&2
      echo "Unlock it, keep it on the same Wi-Fi network as this Mac, and make sure" >&2
      echo "it has been paired once by USB with Developer Mode enabled." >&2
      exit 1
      ;;
  esac
  exit 0
fi

echo "Generating the Xcode project..."
xcodegen generate --spec "$IOS_DIR/project.yml"

echo "Building and signing den for $DEVICE_ID..."
xcodebuild -project "$IOS_DIR/Den.xcodeproj" -scheme Den -configuration Debug \
  -destination "id=$DEVICE_ID" -derivedDataPath "$BUILD_DIR" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM="$TEAM_ID" build

if [[ ! -d "$APP_PATH" ]]; then
  echo "The expected app bundle was not produced: $APP_PATH" >&2
  exit 1
fi

echo "Installing den on the iPhone (USB or local Wi-Fi)..."
xcrun devicectl device install app --device "$DEVICE_ID" --timeout 90 "$APP_PATH"

if ! "$LAUNCH"; then
  echo "den was installed successfully."
  exit 0
fi

echo "Launching den..."
if ! xcrun devicectl device process launch --device "$DEVICE_ID" --timeout 30 app.den.care; then
  echo "den is installed, but launch did not complete."
  echo "Unlock the iPhone. For a first install, trust your Apple Development profile in Settings > General > VPN & Device Management, then open den."
  exit 1
fi

echo "den was installed and launched successfully."
