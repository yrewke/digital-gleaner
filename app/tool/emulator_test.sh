#!/bin/bash
# Installs the engine check APK (integration_test/android_engine_main.dart) on
# the running emulator and waits for its result in the log.
#   emulator_test.sh <apk>
# The emulator is x86_64 and translates the arm64 code, so times mean little.
# Only a crash inside that translator earns a new attempt.
id=com.irewak.digital_gleaner
adb uninstall $id >/dev/null 2>&1
adb install "$1" || exit 1
for attempt in 1 2 3; do
  echo "=========== attempt $attempt"
  adb logcat -G 16M; adb logcat -c; adb logcat -b crash -c
  adb shell am force-stop $id
  adb shell monkey -p $id -c android.intent.category.LAUNCHER 1 >/dev/null
  for _ in $(seq 200); do
    sleep 3
    adb logcat -d -s flutter:I | grep -o "ENGINE .*" > result.txt
    grep -q "^ENGINE DONE" result.txt && break
    adb shell pidof $id >/dev/null || { echo "APP DIED"; break; }
  done
  cat result.txt
  adb logcat -d -b crash > crash.txt
  # The engine processes are killed on purpose; a native crash is not that.
  [ -s crash.txt ] && { echo "=========== crash log"; tail -60 crash.txt | cut -c1-200; }
  grep -q "^ENGINE DONE failed=0" result.txt && { echo "RESULT: passed on attempt $attempt"; exit 0; }
  grep -E "#00 pc" crash.txt | tail -1 | grep -q "/system/lib64/libndk_translation.so" || break
  echo "TRANSLATOR CRASH: emulator fault, trying again"
done
echo "RESULT: failed"
adb logcat -d | grep -E "python|chaquo|AndroidRuntime|linker|DEBUG|gleaner" | tail -120 | cut -c1-220
exit 1
