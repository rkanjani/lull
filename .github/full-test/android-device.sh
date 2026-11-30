#!/bin/bash
# Runs from android/. Instrumented tests, then a release build launched with no BedJet around.
api="$1"
status=0
./gradlew :app:connectedDebugAndroidTest \
  -Pandroid.testInstrumentationRunnerArguments.notClass=com.rohankanjani.lull.StoreScreenshots --continue || { echo "::error::connected tests failed on API $api"; status=1; }
# Print every test that didn't pass, with the start of its stack trace, since artifacts can't be read from where these results are checked.
python3 - <<'PY'
import glob, xml.etree.ElementTree as ET
total = failed = 0
for path in glob.glob("app/build/outputs/androidTest-results/connected/**/*.xml", recursive=True):
    for case in ET.parse(path).getroot().iter("testcase"):
        total += 1
        for bad in list(case.findall("failure")) + list(case.findall("error")):
            failed += 1
            text = (bad.text or bad.get("message") or "").strip().splitlines()
            print(f"FAILED {case.get('classname')}.{case.get('name')}")
            for line in text[:(250 if 'Tree:' in (bad.text or '') else 12)]:
                print("    " + line)
print(f"Instrumented tests: {total} run, {failed} failed")
PY
adb uninstall com.rohankanjani.lull >/dev/null 2>&1
adb uninstall com.rohankanjani.lull.test >/dev/null 2>&1
adb install app/build/outputs/apk/release/app-release.apk || { echo "::error::release install failed"; exit 1; }
adb logcat -c
adb shell am start -W -n com.rohankanjani.lull/.MainActivity
sleep 20
if adb shell pidof com.rohankanjani.lull; then echo "OK: release build still running after 20 s"; else echo "::error::release build not running"; status=1; fi
adb logcat -d -b crash > /tmp/crash.txt
if [ -s /tmp/crash.txt ]; then echo "::error::crash log on API $api"; cat /tmp/crash.txt; status=1; else echo "OK: empty crash log"; fi
adb logcat -d | grep -E "AndroidRuntime|FATAL|com.rohankanjani.lull" | tail -60
adb shell screencap -p /sdcard/launch.png && adb pull /sdcard/launch.png "app/build/release-launch-$api.png"
exit $status
