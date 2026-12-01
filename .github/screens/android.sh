#!/bin/bash
# Runs from android/. Captures the store screens and the 1.3 features, then pulls them into shots/.
./gradlew :app:connectedDebugAndroidTest \
  -Pandroid.testInstrumentationRunnerArguments.class=com.rohankanjani.lull.StoreScreenshots,com.rohankanjani.lull.FeatureShots \
  -Pandroid.testInstrumentationRunnerArguments.storeShots=true \
  -Pandroid.testInstrumentationRunnerArguments.featureShots=true \
  -Pandroid.injected.androidTest.leaveApksInstalledAfterRun=true || echo "::warning::shot tests reported a failure"
mkdir -p shots
adb pull /sdcard/Android/data/com.rohankanjani.lull/files/store shots/store || true
adb pull /sdcard/Android/data/com.rohankanjani.lull/files/features shots/features || true
for f in shots/store/*.png; do [ -e "$f" ] && mv "$f" "shots/android-store-$(basename "$f")"; done
mv shots/features/* shots/ 2>/dev/null || true
ls -la shots
exit 0
