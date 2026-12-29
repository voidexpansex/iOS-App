#!/bin/bash
# Use the current Xcode selection and an installed, matching simulator only.
set -eo pipefail
cd "$(dirname "$0")/.."
xcodebuild -version
xcodebuild -showsdks
device="$(xcrun simctl list devices available -j | python3 -c '
import json,sys
matches=[]
for runtime,devices in json.load(sys.stdin)["devices"].items():
    if ".iOS-26-" not in runtime:
        continue
    version=tuple(map(int,runtime.split("iOS-")[1].split("-")))
    for device in devices:
        if device.get("deviceTypeIdentifier")=="com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max":
            matches.append((version,device["udid"]))
if not matches:
    sys.exit("需要 iOS 26 的 iPhone 17 Pro Max 模擬器，未改用其他機型")
print(max(matches)[1])')"
echo "Testing Mist on iPhone 17 Pro Max ($device)"
options=()
if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
    options=(-resultBundlePath "$RUNNER_TEMP/Mist.xcresult")
fi
xcodebuild -project Mist.xcodeproj -scheme Mist -configuration Debug \
  -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO \
  "${options[@]}" -only-testing:MistTests -only-testing:MistUITests test
