#!/bin/bash
# Runs from android/. Captures the store screens and the 1.3 features, then pulls them into shots/.
./gradlew :app:connectedDebugAndroidTest \
  -Pandroid.testInstrumentationRunnerArguments.class=com.rohankanjani.lull.StoreScreenshots,com.rohankanjani.lull.FeatureShots \
  -Pandroid.testInstrumentationRunnerArguments.storeShots=true \
  -Pandroid.testInstrumentationRunnerArguments.featureShots=true \
  -Pandroid.injected.androidTest.leaveApksInstalledAfterRun=true || echo "::warning::shot tests reported a failure"
mkdir -p shots
python3 - <<'PY' | tee shots/android-test-results.txt
import glob, xml.etree.ElementTree as ET
for path in glob.glob("app/build/outputs/androidTest-results/connected/**/*.xml", recursive=True):
    for case in ET.parse(path).getroot().iter("testcase"):
        bad = case.findall("failure") + case.findall("error")
        print(("FAILED " if bad else "passed ") + f"{case.get('classname')}.{case.get('name')}")
        for b in bad:
            for line in (b.text or "").strip().splitlines()[:25]:
                print("    " + line)
PY
adb pull /sdcard/Android/data/com.rohankanjani.lull/files/store shots/store || true
adb pull /sdcard/Android/data/com.rohankanjani.lull/files/features shots/features || true
for f in shots/store/*.png; do [ -e "$f" ] && mv "$f" "shots/android-store-$(basename "$f")"; done
mv shots/features/* shots/ 2>/dev/null || true
ls -la shots
exit 0
