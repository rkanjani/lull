#!/bin/bash
# Runs from android/. Captures the store screens and the 1.3 features, then pulls them into shots/.
mkdir -p shots
run() { # class, extra argument
  adb logcat -c
  ./gradlew :app:connectedDebugAndroidTest \
    -Pandroid.testInstrumentationRunnerArguments.class="com.rohankanjani.lull.$1" \
    -Pandroid.testInstrumentationRunnerArguments.$2=true \
    -Pandroid.injected.androidTest.leaveApksInstalledAfterRun=true || echo "::warning::$1 reported a failure"
  { echo "===== $1"; python3 - <<'PY'
import glob, xml.etree.ElementTree as ET
for path in glob.glob("app/build/outputs/androidTest-results/connected/**/*.xml", recursive=True):
    for case in ET.parse(path).getroot().iter("testcase"):
        bad = case.findall("failure") + case.findall("error")
        print(("FAILED " if bad else "ran ") + f"{case.get('classname')}.{case.get('name')}")
        for b in bad:
            for line in (b.text or "").strip().splitlines()[:25]:
                print("    " + line)
PY
    echo "--- crash log"; adb logcat -d -b crash | tail -60
    echo "--- FeatureShots log"; adb logcat -d -s FeatureShots:* TestRunner:* | tail -80
  } >> shots/android-test-results.txt
}
run StoreScreenshots storeShots
run FeatureShots featureShots
adb pull /sdcard/Android/data/com.rohankanjani.lull/files/store shots/store || true
adb pull /sdcard/Android/data/com.rohankanjani.lull/files/features shots/features || true
for f in shots/store/*.png; do [ -e "$f" ] && mv "$f" "shots/android-store-$(basename "$f")"; done
mv shots/features/* shots/ 2>/dev/null || true
ls -la shots
cat shots/android-test-results.txt
exit 0
