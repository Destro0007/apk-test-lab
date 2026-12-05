#!/usr/bin/env bash
# usage: test.sh <apk> <outdir> [taps] [expect]
APK="$1"; OUT="$2"; TAPS="$3"; EXPECT="$4"
mkdir -p "$OUT"; R="$OUT/report.md"; : > "$R"
FAILS=0; WARNS=0
say(){ echo "$*" | tee -a "$R"; }
ok(){ say "| ✅ | $1 | $2 |"; }
warn(){ say "| ⚠️ | $1 | $2${3:+<br>💡 **How to fix:** $3} |"; WARNS=$((WARNS+1)); }
bad(){ say "| ❌ | $1 | $2${3:+<br>💡 **How to fix:** $3} |"; FAILS=$((FAILS+1)); }
shot(){ adb exec-out screencap -p > "$OUT/$1.png" 2>/dev/null; convert "$OUT/$1.png" -resize 360x "$OUT/$1.png" 2>/dev/null; }
dump(){ rm -f /tmp/ui.xml; for k in 1 2 3; do adb shell rm -f /sdcard/ui.xml; adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1 && break; sleep 1; done; }
explain(){ # prints plain-English cause for the newest crash in logcat
  local blk; blk=$(grep -A14 "FATAL EXCEPTION" /tmp/lastcrash.log 2>/dev/null | head -16)
  [ -z "$blk" ] && return
  local exc; exc=$(echo "$blk" | grep -m1 -oE "[A-Za-z.$]+(Exception|Error)[:)]?" | tr -d ':)')
  local where; where=$(echo "$blk" | grep -m1 "at $PKG" | sed 's/.*at //' | cut -c1-120)
  local why="The app hit an unexpected error."
  case "$exc" in
    *NullPointerException) why="The code used something that was empty (null). Usually a missing value, a view that was not found, or data that was not set up yet. Add a null check or set the value first.";;
    *ClassNotFoundException|*NoClassDefFoundError) why="A class the app needs is missing from the APK. Check the dependencies and proguard/R8 rules.";;
    *Resources\$NotFoundException) why="The app asked for a resource (image, text, colour, layout) that does not exist.";;
    *InflateException) why="A layout file is broken or uses a view that is not available.";;
    *SecurityException) why="The app tried something it has no permission for. Add the permission to the manifest, or ask the user for it.";;
    *ActivityNotFoundException) why="The app tried to open a screen that is not declared in the manifest.";;
    *IllegalStateException) why="The app did something at the wrong time (for example touching a screen that was already closed).";;
    *IndexOutOfBoundsException) why="The code read past the end of a list.";;
    *NumberFormatException) why="The app tried to turn text into a number, but the text was not a number (maybe empty).";;
    *ArithmeticException) why="A maths problem, usually dividing by zero.";;
    *OutOfMemoryError) why="The app used too much memory (usually large images).";;
    *NetworkOnMainThreadException) why="The app used the network on the main thread. Move it to a background thread.";;
    *UnsatisfiedLinkError) why="A native library is missing for this CPU type.";;
    *BadTokenException) why="The app tried to show a dialog or window when its screen was not ready.";;
  esac
  say ""; say "### Crash explained"; say ""
  say "- **Error type:** \`${exc:-unknown}\`"
  say "- **Where in your code:** \`${where:-not in your own code}\`"
  say "- **Likely cause:** $why"
  say ""; say "<details><summary>Full crash log</summary>"; say ""; say '```'; say "$blk" | cut -c1-200; say '```'; say "</details>"; say ""
}
crashes(){ local c; c=$(adb logcat -d | grep -E "FATAL EXCEPTION|ANR in $PKG" | head -3); [ -n "$c" ] && adb logcat -d > /tmp/lastcrash.log; echo "$c"; }
focused(){ local n=0 k; for k in 1 2 3 4; do n=$(adb shell dumpsys window | grep -c "mCurrentFocus.*$PKG"); [ "$n" != "0" ] && break; sleep 2; done; echo "$n"; }
launch(){ adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; }
BT=$(ls -d "$ANDROID_HOME"/build-tools/* | tail -1); AAPT="$BT/aapt"
BADGE=$($AAPT dump badging "$APK" 2>/dev/null)
PKG=$(echo "$BADGE" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
LABEL=$(echo "$BADGE" | sed -n "s/^application-label:'\(.*\)'/\1/p" | head -1)
say "# APK Test Report: ${LABEL:-$PKG}"
say ""
say "\`$PKG\`"
say ""
say "| | Check | Result |"
say "|---|---|---|"

# ---------- 1. Static analysis ----------
VN=$(echo "$BADGE" | sed -n "s/.*versionName='\([^']*\)'.*/\1/p" | head -1)
VC=$(echo "$BADGE" | sed -n "s/.*versionCode='\([^']*\)'.*/\1/p" | head -1)
MIN=$(echo "$BADGE" | sed -n "s/^sdkVersion:'\([0-9]*\)'.*/\1/p")
TGT=$(echo "$BADGE" | sed -n "s/^targetSdkVersion:'\([0-9]*\)'.*/\1/p")
SIZE=$(du -k "$APK" | cut -f1)
ok "Version" "${VN:-?} (code ${VC:-?}), size $((SIZE/1024)).$(( (SIZE%1024)*10/1024 )) MB"
ok "Android versions" "minSdk ${MIN:-?}, targetSdk ${TGT:-?}"
if [ -n "$TGT" ] && [ "$TGT" -lt 33 ]; then warn "Target SDK" "targetSdk $TGT is old. Google Play needs 34 or higher for new apps." "In app/build.gradle set targetSdk = 35 (and compileSdk = 35), then fix any warnings the build shows."; fi
if echo "$BADGE" | grep -q "application-debuggable"; then warn "Debuggable" "APK is a debug build. Fine for testing, not for release." "For a store release build with: gradle assembleRelease (or bundleRelease) and sign it with your own key."; else ok "Debuggable" "release build"; fi
ABIS=$(echo "$BADGE" | sed -n "s/^native-code: *//p")
[ -n "$ABIS" ] && ok "Native code" "$ABIS" || ok "Native code" "none (runs on every CPU)"
PERMS=$(echo "$BADGE" | sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p" | sed 's/android.permission.//')
RISKY=$(echo "$PERMS" | grep -E "CAMERA|RECORD_AUDIO|READ_CONTACTS|READ_SMS|SEND_SMS|READ_CALL_LOG|ACCESS_FINE_LOCATION|ACCESS_BACKGROUND_LOCATION|READ_EXTERNAL_STORAGE|WRITE_EXTERNAL_STORAGE|MANAGE_EXTERNAL_STORAGE|SYSTEM_ALERT_WINDOW|REQUEST_INSTALL_PACKAGES|BIND_ACCESSIBILITY_SERVICE|QUERY_ALL_PACKAGES" | tr '\n' ' ')
NP=$(echo "$PERMS" | grep -c .)
[ -z "$RISKY" ] && ok "Permissions" "$NP declared, none sensitive" || warn "Permissions" "$NP declared. Sensitive: $RISKY" "Remove any permission the app does not truly need. For the rest, explain why in the store listing and ask the user at the moment it is needed."
echo "$PERMS" | grep -q INTERNET && ok "Internet" "app can use the network" || ok "Internet" "no internet permission"
SIG=$("$BT/apksigner" verify --print-certs "$APK" 2>&1 | head -3 | tr '\n' ' ')
if echo "$SIG" | grep -qi "Android Debug"; then warn "Signature" "signed with the Android debug key" "Create your own keystore (keytool -genkey) and sign the release with it. Keep it safe: you need the same key for every update."
elif echo "$SIG" | grep -qi "DOES NOT VERIFY\|ERROR"; then bad "Signature" "invalid signature" "Re-sign the APK with apksigner using your keystore."
else ok "Signature" "valid"; fi

# ---------- 2. Install ----------
adb logcat -c
if ! adb install -r -d "$APK" >/tmp/inst.txt 2>&1; then bad "Install" "$(tr '\n' ' ' < /tmp/inst.txt | cut -c1-160)"; say ""; say "**RESULT: FAIL**"; exit 0; fi
ok "Install" "installed on Android 14 emulator"

# ---------- 3. Launch ----------
ACT=$(adb shell cmd package resolve-activity --brief -c android.intent.category.LAUNCHER "$PKG" | tail -1 | tr -d '\r')
adb shell am force-stop "$PKG"; sleep 1
WT=$(adb shell am start -W -n "$ACT" 2>/dev/null | tr -d '\r')
TT=$(echo "$WT" | sed -n 's/.*TotalTime: *\([0-9]*\).*/\1/p')
sleep 6; shot 01-opened
if [ "$(focused)" = "0" ]; then bad "Opens" "app did not appear on screen" "Check that the manifest has a launcher activity with android:exported=\"true\" and the MAIN/LAUNCHER intent-filter."; else ok "Opens" "visible on screen"; fi
if [ -n "$TT" ]; then
  if [ "$TT" -gt 3000 ]; then warn "Cold start" "${TT} ms (slow)" "Do less in Application.onCreate and the first Activity.onCreate. Load data in the background and show the screen first."; else ok "Cold start" "${TT} ms"; fi
fi
MEM=$(adb shell dumpsys meminfo "$PKG" | grep -m1 "TOTAL" | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+$/){print $i; exit}}')
[ -n "$MEM" ] && { [ "$MEM" -gt 400000 ] && warn "Memory" "$((MEM/1024)) MB used at start (high)" "Shrink or lazy-load big images (use inSampleSize or an image library) and avoid keeping large lists in memory." || ok "Memory" "$((MEM/1024)) MB used at start"; }
if [ -n "$LIGHT" ]; then
  printf 'VERSION=%s\nSIZE_KB=%s\nCOLD_MS=%s\nMEM_KB=%s\nFAILS=%s\nWARNS=%s\nLABEL=%s\n' "$VN" "$SIZE" "$TT" "$MEM" "$FAILS" "$WARNS" "$LABEL" > "$OUT/metrics.txt"; exit 0
fi
[ -n "$(crashes)" ] && bad "Startup crash" "$(crashes | head -1 | cut -c1-150)" "See the Crash explained section below."

# ---------- 4. Accessibility quick scan ----------
dump
if [ -s /tmp/ui.xml ]; then
  A11Y=$(python3 - <<'PY'
import re,xml.etree.ElementTree as ET
t=ET.parse('/tmp/ui.xml'); n=0;tot=0
for e in t.iter('node'):
    if e.get('clickable')=='true':
        tot+=1
        if not e.get('text') and not e.get('content-desc'):
            # a clickable container may hold labelled children
            if not any(c.get('text') or c.get('content-desc') for c in e.iter('node') if c is not e): n+=1
print(f"{n} {tot}")
PY
)
  set -- $A11Y
  [ "$1" -gt 0 ] && warn "Accessibility" "$1 of $2 tappable items have no label for screen readers" "Give each icon button a description: android:contentDescription=\"Delete\" (or view.setContentDescription)." || ok "Accessibility" "all $2 tappable items are labelled"
else
  ok "Accessibility" "skipped (screen keeps changing)"
fi

# ---------- 5. Optional scripted taps ----------
if [ -n "$TAPS" ]; then
  for t in $TAPS; do
    if [ "${t#type:}" != "$t" ]; then adb shell input text "${t#type:}"; sleep 1; continue; fi
    t="${t//_/ }"
    dump; xy=""; [ -s /tmp/ui.xml ] && xy=$(python3 scripts/tap.py /tmp/ui.xml "^$(printf '%s' "$t" | sed 's/[][\.*^$+?(){}|/]/\\&/g')$")
    if [ -n "$xy" ]; then adb shell input tap $xy; else warn "Scripted tap" "could not find \"$t\" on screen"; fi
    sleep 1
  done
  shot 02-after-taps
  if [ -n "$(crashes)" ]; then bad "Your tap script" "the app crashed during your taps" "See the Crash explained section below."; CRASHED_IN_TAPS=1; fi
  dump
  if [ -n "$EXPECT" ] && [ -z "$CRASHED_IN_TAPS" ]; then
    EXPECT="${EXPECT//_/ }"
    if [ ! -s /tmp/ui.xml ]; then warn "Expected text" "could not read the screen, check 02-after-taps.png"
    elif grep -q "text=\"$EXPECT\"" /tmp/ui.xml; then ok "Expected text" "found \"$EXPECT\" after your taps"
    else bad "Expected text" "\"$EXPECT\" not found after your taps"; fi
  fi
  [ -z "$CRASHED_IN_TAPS" ] && [ -z "$EXPECT" ] && ok "Scripted taps" "ran without problems"
fi

# ---------- 5b. Saved test steps ----------
if [ -n "$STEPS" ] && [ -f "$STEPS" ]; then
  n=0
  while IFS= read -r -u 3 line || [ -n "$line" ]; do
    line="${line%$'\r'}"; case "$line" in ''|\#*) continue;; esac
    n=$((n+1)); cmd="${line%% *}"; arg="${line#* }"; [ "$arg" = "$line" ] && arg=""
    nn=$(printf '%02d' $n); label="Step $n: $line"
    case "$cmd" in
      tap)
        dump; xy=""; [ -s /tmp/ui.xml ] && xy=$(python3 scripts/tap.py /tmp/ui.xml "^$(printf '%s' "$arg" | sed 's/[][\.*^$+?(){}|/]/\\&/g')$")
        if [ -n "$xy" ]; then adb shell input tap $xy; sleep 1; shot "s-$nn"; [ -n "$(crashes)" ] && { bad "$label" "the app crashed" "See Crash explained below."; break; } || ok "$label" "done"
        else shot "s-$nn"; bad "$label" "could not find \"$arg\" on screen" "Check the spelling, or look at the screenshot s-$nn.png to see what was on screen."; break; fi;;
      type) adb shell input text "$(printf '%s' "$arg" | sed 's/ /%s/g')"; sleep 1; shot "s-$nn"; ok "$label" "typed";;
      wait) sleep "${arg:-1}"; ok "$label" "waited";;
      back) adb shell input keyevent KEYCODE_BACK; sleep 1; shot "s-$nn"; ok "$label" "pressed Back";;
      expect|expect_not)
        dump; shot "s-$nn"
        if [ ! -s /tmp/ui.xml ]; then warn "$label" "could not read the screen (it keeps changing). Look at s-$nn.png."
        else
          found=0; grep -qiE "(text|content-desc)=\"[^\"]*$(printf '%s' "$arg" | sed 's/[][\.*^$+?(){}|/]/\\&/g')[^\"]*\"" /tmp/ui.xml && found=1
          if [ "$cmd" = expect ]; then [ $found = 1 ] && ok "$label" "found on screen" || { bad "$label" "\"$arg\" is not on screen" "Check what the app showed in s-$nn.png."; break; }
          else [ $found = 0 ] && ok "$label" "not on screen, as expected" || { bad "$label" "\"$arg\" is on screen but should not be" "Check what the app showed in s-$nn.png."; break; }
          fi
        fi;;
      *) warn "$label" "unknown command \"$cmd\" (use tap, type, wait, back, expect, expect_not)";;
    esac
  done 3< "$STEPS"
fi

# ---------- 6. Screen variations ----------
variant(){ # name, setup-cmds, shotname
  adb logcat -c; eval "$2"; sleep 4; launch; sleep 3; shot "$3"
  if [ -n "$(crashes)" ]; then bad "$1" "crashed: $(crashes | head -1 | cut -c1-120)" "Screens must cope with other sizes, rotation and font scale: avoid fixed pixel sizes, use match_parent/weights, and save state in onSaveInstanceState."
  elif [ "$(focused)" = "0" ]; then warn "$1" "app not in front afterwards" "The app may have closed or hung when the screen changed. Handle configuration changes and avoid blocking the main thread."
  else ok "$1" "no crash, app still showing"; fi
}
variant "Small phone screen" "adb shell wm size 480x800; adb shell wm density 240" 03-small
adb shell wm size reset; adb shell wm density reset
variant "Tablet-size screen" "adb shell wm size 1600x2560; adb shell wm density 320" 04-tablet
adb shell wm size reset; adb shell wm density reset
variant "Landscape" "adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation 1" 05-landscape
adb shell settings put system user_rotation 0
variant "Dark mode" "adb shell cmd uimode night yes" 06-dark
adb shell cmd uimode night no
variant "Large text (200%)" "adb shell settings put system font_scale 2.0" 07-bigtext
adb shell settings put system font_scale 1.0
sleep 2

# ---------- 7. Lifecycle ----------
adb logcat -c
adb shell input keyevent KEYCODE_HOME; sleep 3; launch; sleep 3
if [ -n "$(crashes)" ]; then bad "Background and resume" "crashed when coming back" "Do not keep references to a destroyed Activity. Restore state in onCreate/onResume and re-create anything Android may have freed."; else ok "Background and resume" "survives going to Home and back"; fi
adb logcat -c
adb shell pm clear "$PKG" >/dev/null 2>&1; sleep 1; launch; sleep 6; shot 08-fresh
if [ -n "$(crashes)" ]; then bad "Fresh data start" "crashes after clearing data" "On first run, saved settings do not exist yet. Provide defaults and null-check everything you read from storage."; elif [ "$(focused)" = "0" ]; then warn "Fresh data start" "did not open after clearing data" "Make sure the first screen works with empty data."; else ok "Fresh data start" "opens fine with no saved data (first-run)"; fi

# ---------- 7b. Offline ----------
adb logcat -c
adb shell svc wifi disable >/dev/null 2>&1; adb shell svc data disable >/dev/null 2>&1
adb shell cmd connectivity airplane-mode enable >/dev/null 2>&1; sleep 4
adb shell pm clear "$PKG" >/dev/null 2>&1; launch; sleep 6; shot 08b-offline
adb shell monkey -p "$PKG" --throttle 100 --pct-syskeys 0 -s 5 150 >/dev/null 2>&1
if [ -n "$(crashes)" ]; then bad "Offline (no internet)" "crashed with no connection" "Wrap network calls in try/catch, show a friendly message, and never assume a server response arrives."
elif [ "$(focused)" = "0" ]; then warn "Offline (no internet)" "app not in front afterwards"
else ok "Offline (no internet)" "works without a connection, no crash"; fi
adb shell cmd connectivity airplane-mode disable >/dev/null 2>&1; adb shell svc wifi enable >/dev/null 2>&1; adb shell svc data enable >/dev/null 2>&1; sleep 3

# ---------- 8. Stress ----------
adb logcat -c; launch; sleep 3
adb shell monkey -p "$PKG" --throttle 80 --pct-syskeys 0 -s 11 600 >/tmp/monkey.txt 2>&1
CR=$(crashes)
if [ -n "$CR" ]; then bad "Stress test (600 random taps)" "crashed: $(echo "$CR" | head -1 | cut -c1-150)" "Random taps hit odd button orders. See Crash explained, then guard against double taps and half-filled forms."
else ok "Stress test (600 random taps)" "no crash, no freeze"; fi
shot 09-after-stress
ERRS=$(adb logcat -d -v brief *:E | grep -iE "$PKG|AndroidRuntime" | head -5 | cut -c1-170)
[ -n "$ERRS" ] && { say ""; say "<details><summary>Error lines from the app log</summary>"; say ""; say '```'; say "$ERRS"; say '```'; say "</details>"; }

# ---------- crash detective ----------
if [ "$FAILS" -gt 0 ]; then
  grep -q "FATAL EXCEPTION" /tmp/lastcrash.log 2>/dev/null && explain
fi
# ---------- metrics for comparing versions ----------
printf 'VERSION=%s\nSIZE_KB=%s\nCOLD_MS=%s\nMEM_KB=%s\nFAILS=%s\nWARNS=%s\nLABEL=%s\n' "$VN" "$SIZE" "$TT" "$MEM" "$FAILS" "$WARNS" "$LABEL" > "$OUT/metrics.txt"
# ---------- contact sheet ----------
montage "$OUT"/0*.png "$OUT"/s-*.png -tile 5x -geometry 220x+6+6 -background '#101418' "$OUT/overview.png" 2>/dev/null

say ""
if [ "$FAILS" -gt 0 ]; then say "## RESULT: FAIL ($FAILS problem(s), $WARNS warning(s))"
elif [ "$WARNS" -gt 0 ]; then say "## RESULT: PASS with $WARNS warning(s)"
else say "## RESULT: PASS"; fi
