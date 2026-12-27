#!/usr/bin/env bash
# Execute from any directory on a Mac with a compatible full Xcode installation.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/reports
exec > >(tee build/reports/build.log) 2>&1

result_dir="$PWD/build/Tests.xcresult"
if [[ -e "$result_dir" ]]; then
    echo "Testergebnis existiert schon. Vor einem neuen Lauf build/Tests.xcresult umbenennen."
    exit 1
fi

save_results() {
    if [[ -d "$result_dir" ]]; then
        ditto -c -k --norsrc --keepParent "$result_dir" build/reports/Tests.xcresult.zip
    fi
}
trap save_results EXIT

if [[ -n "${DEVELOPER_DIR:-}" && ! -x "$DEVELOPER_DIR/usr/bin/xcodebuild" ]]; then
    echo "Xcode fehlt unter $DEVELOPER_DIR. Verfügbare Installationen:"
    ls -d /Applications/Xcode*.app
    exit 1
fi
xcodebuild -version
xcrun swift --version
xcodebuild -showsdks
plutil -lint Config/GymCam-Info.plist GymCam/Resources/PrivacyInfo.xcprivacy GymCam.xcodeproj/project.pbxproj
common=(-project GymCam.xcodeproj -scheme GymCam)
xcodebuild -list -project GymCam.xcodeproj
# There are no external packages. Also validates the graph if packages are added later.
xcodebuild "${common[@]}" -resolvePackageDependencies
xcrun simctl list devices available
simulator_id="$(python3 scripts/select_simulator.py)"
echo "Verwende iPhone-Simulator $simulator_id"
xcrun simctl bootstatus "$simulator_id" -b >build/reports/simulator-boot.log 2>&1 &
boot_pid=$!
simulator=(-destination "platform=iOS Simulator,id=$simulator_id" -derivedDataPath build/Simulator -configuration Debug)
xcodebuild "${common[@]}" "${simulator[@]}" build-for-testing
wait "$boot_pid"
xcodebuild "${common[@]}" "${simulator[@]}" -parallel-testing-enabled NO \
    -resultBundlePath "$result_dir" test-without-building
xcrun xcresulttool get test-results summary --path "$result_dir" > build/reports/tests.json
python3 - <<'PY'
import json
from pathlib import Path
summary = json.loads(Path("build/reports/tests.json").read_text())
print("Testergebnis:", summary.get("result"), "·", summary.get("totalTestCount"), "Tests")
if summary.get("result") != "Passed" or not summary.get("passedTests", 0):
    raise SystemExit("Keine erfolgreichen Tests im Ergebnisbündel.")
PY

xcodebuild "${common[@]}" -configuration Release -sdk iphoneos \
    -destination 'generic/platform=iOS' -derivedDataPath build/Device \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= build
python3 scripts/package_ipa.py build/Device/Build/Products/Release-iphoneos/GymCam.app build/GymCam.ipa
