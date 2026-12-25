#!/bin/bash
# Install each APK on the CI emulator, run all steps, print the report.
# The emulator is x86_64 and translates the arm64 code, so times mean nothing,
# and TikTok or YouTube may refuse the runner's data-centre address.
# Only loading is asserted: Python, yt-dlp, cffi, curl_cffi and one request.
id=com.irewak.gleaner_spike.chaquopy
status=0
adb shell getprop ro.product.cpu.abilist
for apk in "$@"; do
  echo "=================== $apk"
  adb uninstall $id >/dev/null 2>&1
  adb install "$apk" || { status=1; continue; }
  adb logcat -c
  adb shell am start -n $id/.MainActivity --ez autorun true
  for _ in $(seq 100); do
    sleep 3
    adb shell run-as $id cat files/report.txt > report.txt 2>/dev/null
    grep -q "ALL STEPS DONE" report.txt && break
    adb shell pidof $id >/dev/null || { echo "PROCESS DIED"; break; }
  done
  cat report.txt
  if ! grep -q "^\[PASS\] 1\." report.txt || ! grep -q "^\[PASS\] 2\." report.txt; then
    status=1
    echo "------- logcat"
    adb logcat -d | grep -E "python|chaquo|DEBUG|AndroidRuntime|linker|libc  " | tail -150
  fi
done
exit $status
