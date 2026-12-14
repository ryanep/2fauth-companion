#!/bin/bash
set -euo pipefail

case "${1:-set}" in
    set) devices=(iphone ipad) ;;
    iphone|ipad) devices=("$1") ;;
    *) echo "Expected set, iphone or ipad" >&2; exit 2 ;;
esac

mkdir -p "${SCREENSHOT_OUTPUT_DIR:?Set SCREENSHOT_OUTPUT_DIR}" Tests/UI/Generated
export SCREENSHOT_OUTPUT_DIR="$(cd "$SCREENSHOT_OUTPUT_DIR" && pwd)"
# Xcode doesn't always forward custom environment variables to the UI test runner.
output_file=Tests/UI/Generated/screenshot-output-dir.txt
printf '%s\n' "$SCREENSHOT_OUTPUT_DIR" > "$output_file"
trap 'rm -f "$output_file"' EXIT

build=(-project 2FAuth.xcodeproj -scheme 2FAuth -derivedDataPath .build/screenshots)
if [[ -n "${SCREENSHOT_VERSION:-}" ]]; then
    build+=("MARKETING_VERSION=$SCREENSHOT_VERSION")
fi
xcodebuild build-for-testing "${build[@]}" -destination 'generic/platform=iOS Simulator'

capture() (
    set -e
    device=$1
    if [[ "$device" == iphone ]]; then
        id=${IPHONE_SIM_ID:?Set IPHONE_SIM_ID}
        suite=IPhone
    else
        id=${IPAD_SIM_ID:?Set IPAD_SIM_ID}
        suite=IPad
    fi
    prefix="2FAuthUITests/TwoFAuthUITests/testCapture$suite"
    files=("$SCREENSHOT_OUTPUT_DIR/$device"-{login,accounts,add-account,settings}-{light,dark}.png)
    rm -f "${files[@]}"
    cleanup() {
        xcrun simctl status_bar "$id" clear || true
        xcrun simctl shutdown "$id" || true
    }
    trap cleanup EXIT
    xcrun simctl bootstatus "$id" -b
    xcrun simctl status_bar "$id" override --time "9:41" --dataNetwork wifi --wifiMode active \
        --wifiBars 3 --cellularMode active --cellularBars 4 --operatorName " " --batteryState discharging --batteryLevel 100
    xcodebuild test-without-building "${build[@]}" -destination "platform=iOS Simulator,id=$id" \
        -parallel-testing-enabled NO \
        -only-testing:"${prefix}LightScreenshots" -only-testing:"${prefix}DarkScreenshots"
    for file in "${files[@]}"; do
        if [[ ! -s "$file" ]]; then
            echo "Missing screenshot: $file" >&2
            exit 1
        fi
    done
)

# Keep errexit inside the subshell; collect both results even when the first fails.
set +e
status=0
for device in "${devices[@]}"; do
    capture "$device"
    result=$?
    echo "$device screenshot status: $result"
    if [[ $result -ne 0 ]]; then status=1; fi
done
exit "$status"
