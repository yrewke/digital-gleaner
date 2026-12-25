#!/bin/bash
# Install each APK on the CI emulator, run all steps twice, print both reports,
# then press Copy report (the app reads the clipboard back and logs the result).
# The emulator is x86_64 and translates the arm64 code, so times mean little,
# and TikTok or YouTube may refuse the runner's data-centre address.
# Asserted: Python, yt-dlp, cffi, curl_cffi and one request work; copy works.
id=com.irewak.gleaner_spike.chaquopy
status=0

crash_log() {
  sleep 5
  adb logcat -d -b crash | tail -150
  adb logcat -d | grep -E "ActivityManager.*($id|lowmemory)|lmkd|Fatal signal|libndk_translation" | tail -30
}

wait_done() {
  for _ in $(seq 100); do
    sleep 3
    adb shell run-as $id cat files/report.txt > report.txt 2>/dev/null
    grep -q "ALL STEPS DONE" report.txt && break
    adb shell pidof $id >/dev/null || { echo "PROCESS DIED"; crash_log; break; }
  done
  cat report.txt
  grep -q "^\[PASS\] 1\." report.txt && grep -q "^\[PASS\] 2\." report.txt
}

tap() {  # tap the first element whose text starts with $1
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null
  adb exec-out cat /sdcard/ui.xml > ui.xml
  adb shell input tap $(python3 - "$1" <<'PY'
import re, sys, xml.etree.ElementTree as ET
node = next(n for n in ET.parse("ui.xml").iter("node") if n.get("text", "").lower().startswith(sys.argv[1].lower()))
x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
print((x1 + x2) // 2, (y1 + y2) // 2)
PY
)
}

adb shell getprop ro.product.cpu.abilist
for apk in "$@"; do
  name=$(basename "$apk" .apk)
  echo "=================== $name, first run"
  adb uninstall $id >/dev/null 2>&1
  adb install "$apk" || { status=1; continue; }
  adb logcat -c
  adb shell am start -n $id/.MainActivity --ez autorun true
  if ! wait_done; then
    status=1
    echo "------- logcat"
    adb logcat -d | grep -E "python|chaquo|DEBUG|AndroidRuntime|linker|libc  " | tail -150
    continue
  fi
  echo "=================== $name, second run in the same process"
  tap "Run all"
  wait_done || status=1
  adb exec-out screencap -p > "$name.png"
  tap "Copy report"
  sleep 2
  adb logcat -d -s spike:I | grep "Report copied" || { echo "COPY FAILED"; status=1; }
done
exit $status
