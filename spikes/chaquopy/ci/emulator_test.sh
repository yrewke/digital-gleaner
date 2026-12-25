#!/bin/bash
# Install each APK on the CI emulator, run all steps twice, print both reports,
# then press Copy report (the app reads the clipboard back and logs the result).
# The emulator is x86_64 and translates the arm64 code, so times mean little,
# and TikTok or YouTube may refuse the runner's data-centre address.
# Asserted: both runs finish; Python, yt-dlp, cffi, curl_cffi and one request
# work; copy works. Steps 3 to 6 are only reported.
id=com.irewak.gleaner_spike.chaquopy
status=0

crash_log() {  # exit 0 if the emulator's own arm64 translator crashed (top frame)
  sleep 5
  adb logcat -d -b crash > crash.txt
  tail -60 crash.txt | cut -c1-200
  grep -E "#00 pc" crash.txt | tail -1 | grep -q "/system/lib64/libndk_translation.so"
}

wait_done() {
  for _ in $(seq 100); do
    sleep 3
    adb shell run-as $id cat files/report.txt > report.txt 2>/dev/null
    grep -q "ALL STEPS DONE" report.txt && break
    adb shell pidof $id >/dev/null || { echo "PROCESS DIED"; break; }
  done
  cat report.txt
  grep -q "ALL STEPS DONE" report.txt && grep -q "^\[PASS\] 1\." report.txt && grep -q "^\[PASS\] 2\." report.txt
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
  adb uninstall $id >/dev/null 2>&1
  adb install "$apk" || { status=1; continue; }
  # Both runs must finish in one process. Only a crash of the translator
  # itself earns a new attempt; any other death or failure fails the job.
  result=failed
  for attempt in 1 2 3 4; do
    echo "=================== $name, attempt $attempt, first run"
    adb logcat -c; adb logcat -b crash -c
    adb shell am force-stop $id
    adb shell am start -n $id/.MainActivity --ez autorun true
    if wait_done; then
      echo "=================== $name, attempt $attempt, second run in the same process"
      tap "Run all"
      wait_done && { result=passed; break; }
    fi
    grep -q "ALL STEPS DONE" report.txt && break
    crash_log || break
    echo "TRANSLATOR CRASH: emulator fault, trying again"
  done
  echo "RESULT $name: $result on attempt $attempt"
  [ $result = passed ] || { status=1; adb logcat -d | grep -E "python|chaquo|AndroidRuntime|linker" | tail -100; continue; }
  adb exec-out screencap -p > "$name.png"
  tap "Copy report"
  sleep 2
  adb logcat -d -s spike:I | grep "Report copied" || { echo "COPY FAILED"; status=1; }
done
exit $status
