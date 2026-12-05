#!/usr/bin/env bash
# usage: test.sh <apk> <outdir> [taps] [expect]
APK="$1"; OUT="$2"; TAPS="$3"; EXPECT="$4"
mkdir -p "$OUT"; R="$OUT/report.md"; : > "$R"
say(){ echo "$*" | tee -a "$R"; }
shot(){ adb exec-out screencap -p > "$OUT/$1.png"; convert "$OUT/$1.png" -resize 360x "$OUT/$1.png" 2>/dev/null; }
dump(){ rm -f /tmp/ui.xml; for k in 1 2 3; do adb shell rm -f /sdcard/ui.xml; adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1 && break; sleep 1; done; }
AAPT=$(ls "$ANDROID_HOME"/build-tools/*/aapt | tail -1)
PKG=$($AAPT dump badging "$APK" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
say "## Test report for \`$PKG\`"
adb logcat -c
if ! adb install -r "$APK" >/dev/null 2>&1; then say "**RESULT: FAIL** - the APK did not install"; exit 0; fi
say "- Installed OK"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 7
shot 1-opened
FG=$(adb shell dumpsys window | grep -c "mCurrentFocus.*$PKG")
[ "$FG" = "0" ] && say "- WARNING: app did not appear on screen" || say "- App opened on screen"
VERDICT=""
if [ -n "$TAPS" ]; then
  for t in $TAPS; do
    if [ "${t#type:}" != "$t" ]; then adb shell input text "${t#type:}"; say "- typed ${t#type:}"; sleep 1; continue; fi
    t="${t//_/ }"
    dump; xy=""; [ -s /tmp/ui.xml ] && xy=$(python3 scripts/tap.py /tmp/ui.xml "^$(printf '%s' "$t" | sed 's/[][\.*^$+?(){}|/]/\\&/g')$")
    if [ -n "$xy" ]; then adb shell input tap $xy; say "- tapped \"$t\""; else say "- could not find \"$t\" on screen"; fi
    sleep 1
  done
  shot 2-after-taps; dump
  if [ -n "$EXPECT" ]; then
    EXPECT="${EXPECT//_/ }"
    if [ ! -s /tmp/ui.xml ]; then say "- Could not read the screen (it keeps changing). Look at the screenshot."
    elif grep -q "text=\"$EXPECT\"" /tmp/ui.xml; then say "- Found expected text \"$EXPECT\"";
    else say "- Expected text \"$EXPECT\" NOT found"; VERDICT="FAIL"; fi
  fi
fi
adb shell monkey -p "$PKG" --throttle 100 -s 11 300 >/dev/null 2>&1
CR=$(adb logcat -d | grep -E "FATAL EXCEPTION|ANR in $PKG" | head -3)
if [ -n "$CR" ]; then say "- CRASH: $(echo "$CR" | head -1 | cut -c1-180)"; VERDICT="FAIL"; else say "- Survived 300 random taps, no crash"; fi
[ -z "$VERDICT" ] && say "**RESULT: PASS**" || say "**RESULT: FAIL**"
