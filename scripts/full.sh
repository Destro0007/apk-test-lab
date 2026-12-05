adb(){ timeout 150 command adb "$@" </dev/null; }
# Full-depth checks. Sourced by test.sh when DEPTH=full. Uses: ok warn bad crashes focused launch dump shot variant PKG OUT APK PERMS ...
prog(){ echo "[full $(date +%T)] $*"; }
probe(){ # name, ok text, fix
  if [ -n "$(crashes)" ]; then bad "$1" "crashed: $(crashes | head -1 | cut -c40-150)" "$3"
  elif [ "$(focused)" = "0" ]; then warn "$1" "app not in front afterwards" "$3"
  else ok "$1" "$2"; fi
}
reset_all(){
  adb shell wm size reset; adb shell wm density reset
  adb shell settings put system user_rotation 0; adb shell settings put system font_scale 1.0
  adb shell settings put secure font_weight_adjustment 0 >/dev/null 2>&1
  adb shell settings put global low_power 0 >/dev/null 2>&1
  adb shell cmd netpolicy set restrict-background false >/dev/null 2>&1
  adb shell settings put global always_finish_activities 0 >/dev/null 2>&1
  for s in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $s 0 >/dev/null 2>&1; done
  adb shell settings put system time_12_24 12 >/dev/null 2>&1
  adb shell cmd overlay disable com.android.internal.display.cutout.emulation.double >/dev/null 2>&1
  adb shell rm -f /data/local/tmp/fill >/dev/null 2>&1
  timeout 15 adb emu network speed full >/dev/null 2>&1; timeout 15 adb emu network delay none >/dev/null 2>&1
  adb shell cmd connectivity airplane-mode disable >/dev/null 2>&1; adb shell svc wifi enable >/dev/null 2>&1; adb shell svc data enable >/dev/null 2>&1
}
amstart(){ adb shell am start -W -n "$ACT" 2>/dev/null | tr -d '\r'; }
totaltime(){ echo "$1" | sed -n 's/.*TotalTime: *\([0-9]*\).*/\1/p'; }

say "| ℹ️ | **Full depth checks start here** | about 50 extra checks follow |"

prog "A. Visual"
# ===== A. Visual =====
launch; sleep 4; dump
DENS=$(adb shell wm density | grep -oE "[0-9]+" | tail -1)
if [ -s /tmp/ui.xml ]; then
  VIS=$(DENS="${DENS:-420}" python3 - <<'PY'
import os,re,xml.etree.ElementTree as ET
d=int(os.environ['DENS']); mn=int(48*d/160)-3; small=0; tot=0; rects=[]
def rect(e):
    m=re.match(r'\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]',e.get('bounds',''));
    return tuple(map(int,m.groups())) if m else None
for e in ET.parse('/tmp/ui.xml').iter('node'):
    if e.get('clickable')!='true': continue
    if any(c.get('clickable')=='true' for c in e.iter('node') if c is not e): continue
    r=rect(e)
    if not r: continue
    tot+=1; w=r[2]-r[0]; h=r[3]-r[1]
    if min(w,h)<mn: small+=1
    rects.append(r)
ov=0
for i in range(len(rects)):
    for j in range(i+1,len(rects)):
        a,b=rects[i],rects[j]
        ix=max(0,min(a[2],b[2])-max(a[0],b[0])); iy=max(0,min(a[3],b[3])-max(a[1],b[1]))
        ar=min((a[2]-a[0])*(a[3]-a[1]),(b[2]-b[0])*(b[3]-b[1]))
        if ar>0 and ix*iy>0.4*ar: ov+=1
print(f"{small} {tot} {ov}")
PY
)
  set -- $VIS
  [ "${1:-0}" -gt 0 ] && warn "Tap target size" "$1 of $2 tappable items are smaller than 48 dp (hard to tap)" "Make buttons at least 48x48 dp: add padding or android:minHeight=\"48dp\" / minWidth." || ok "Tap target size" "all ${2:-0} tappable items are 48 dp or bigger"
  [ "${3:-0}" -gt 0 ] && warn "Overlapping buttons" "$3 pair(s) of tappable items overlap" "Check the layout: give the views their own space (margins, constraints) so one does not cover another." || ok "Overlapping buttons" "no tappable items overlap"
else
  ok "Tap target size" "skipped (screen keeps changing)"
fi
adb exec-out screencap -p > /tmp/full.png 2>/dev/null
SD=$(identify -format "%[fx:standard_deviation]" /tmp/full.png 2>/dev/null)
if [ -n "$SD" ] && awk "BEGIN{exit !($SD < 0.012)}"; then warn "Blank screen" "the first screen looks empty (one flat colour)" "Check the app draws something on start: layout set with setContentView, data not required to show the first frame."; else ok "Blank screen" "the first screen has content"; fi
variant "Camera notch / cutout" "adb shell cmd overlay enable com.android.internal.display.cutout.emulation.double" 20-cutout
adb shell cmd overlay disable com.android.internal.display.cutout.emulation.double >/dev/null 2>&1

prog "B. Devices and screens"
# ===== B. Devices and screens =====
for v in "Foldable (folded)|904x2208|420|21-fold-closed" "Foldable (unfolded)|1768x2208|420|22-fold-open" "Very small old phone|320x480|160|23-tiny" "Very tall 21:9 phone|1080x2520|420|24-tall" "Landscape tablet|2560x1600|320|25-tablet-land" "Low density (120 dpi)|720x1280|120|26-dens120" "Extra-high density (640 dpi)|1440x2960|640|27-dens640" "Display size: large|1080x2340|560|28-dispsize"; do
  IFS='|' read -r vn vs vd vp <<< "$v"
  variant "$vn" "adb shell wm size $vs; adb shell wm density $vd" "$vp"
  adb shell wm size reset; adb shell wm density reset
done
variant "Bold text" "adb shell settings put secure font_weight_adjustment 300" 29-bold
adb shell settings put secure font_weight_adjustment 0 >/dev/null 2>&1
variant "Keyboard open" "adb shell input tap 540 1200; adb shell input text hello" 2a-keyboard
adb shell input keyevent KEYCODE_BACK

prog "C. System settings"
# ===== C. System settings =====
variant "Battery saver on" "adb shell settings put global low_power 1" 2b-battery
adb shell settings put global low_power 0 >/dev/null 2>&1
variant "Data saver on" "adb shell cmd netpolicy set restrict-background true" 2c-datasaver
adb shell cmd netpolicy set restrict-background false >/dev/null 2>&1
variant "Animations 10x slower" "for s in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global \$s 10; done" 2d-slowanim
for s in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $s 0 >/dev/null 2>&1; done
variant "24-hour clock" "adb shell settings put system time_12_24 24" 2e-24h
adb shell settings put system time_12_24 12 >/dev/null 2>&1
variant "Another time zone (Auckland)" "adb shell service call alarm 3 s16 Pacific/Auckland >/dev/null 2>&1" 2f-tz
adb shell service call alarm 3 s16 Asia/Kolkata >/dev/null 2>&1
adb logcat -c; adb shell settings put global always_finish_activities 1
launch; sleep 3; timeout 120 adb shell monkey -p "$PKG" --throttle 120 --pct-syskeys 0 -s 21 80 >/dev/null 2>&1; adb shell pkill monkey >/dev/null 2>&1
adb shell input keyevent KEYCODE_HOME; sleep 2; launch; sleep 3
probe "Don't keep activities" "survives screens being destroyed as soon as you leave them" "Save and restore state: onSaveInstanceState / ViewModel / persisted data, and never rely on a screen staying alive."
adb shell settings put global always_finish_activities 0 >/dev/null 2>&1
adb logcat -c; launch; sleep 3; adb shell input keyevent KEYCODE_HOME; sleep 1
adb shell am send-trim-memory "$PKG" COMPLETE >/dev/null 2>&1; adb shell am kill "$PKG" >/dev/null 2>&1; sleep 2; launch; sleep 4
probe "Low memory (system kills the app)" "comes back cleanly after the system freed its memory" "Restore state when the process is recreated; do not keep important data only in static variables."
prog "low storage"
FREE=$(adb shell df /data 2>/dev/null | tail -1 | awk '{print $4}')
if [ -n "$FREE" ] && [ "$FREE" -gt 200000 ] 2>/dev/null; then
  FILL=$((FREE-80000)); [ "$FILL" -gt 1500000 ] && FILL=1500000
  adb logcat -c; timeout 90 adb shell "fallocate -l ${FILL}K /data/local/tmp/fill" >/dev/null 2>&1
  if adb shell ls /data/local/tmp/fill >/dev/null 2>&1; then
    adb shell pm clear "$PKG" >/dev/null 2>&1; launch; sleep 5
    timeout 120 adb shell monkey -p "$PKG" --throttle 120 --pct-syskeys 0 -s 22 80 >/dev/null 2>&1; adb shell pkill monkey >/dev/null 2>&1
    probe "Little storage left" "no crash while the phone's storage is nearly used up" "Catch IOException/SQLiteFullException when saving, and tell the user to free some space."
    adb shell rm -f /data/local/tmp/fill >/dev/null 2>&1
  else ok "Little storage left" "skipped (this emulator cannot reserve disk space)"; fi
else ok "Little storage left" "skipped (not enough free space to test)"; fi

prog "D. Permissions"
# ===== D. Permissions =====
RT=$(echo "$PERMS" | grep -E "^(CAMERA|RECORD_AUDIO|READ_CONTACTS|WRITE_CONTACTS|READ_CALENDAR|WRITE_CALENDAR|ACCESS_FINE_LOCATION|ACCESS_COARSE_LOCATION|ACCESS_BACKGROUND_LOCATION|READ_EXTERNAL_STORAGE|WRITE_EXTERNAL_STORAGE|READ_MEDIA_IMAGES|READ_MEDIA_VIDEO|READ_MEDIA_AUDIO|POST_NOTIFICATIONS|READ_PHONE_STATE|CALL_PHONE|READ_SMS|SEND_SMS|BODY_SENSORS|ACTIVITY_RECOGNITION|BLUETOOTH_CONNECT|BLUETOOTH_SCAN|NEARBY_WIFI_DEVICES|READ_CALL_LOG)$")
if [ -z "$RT" ]; then ok "Permissions refused" "the app asks for no runtime permissions"; ok "Permission prompts at launch" "none"
else
  adb shell pm clear "$PKG" >/dev/null 2>&1; adb logcat -c
  for p in $RT; do adb shell pm revoke "$PKG" "android.permission.$p" >/dev/null 2>&1; done
  launch; sleep 5; FOC=$(adb shell dumpsys window | grep -m1 mCurrentFocus)
  shot 2g-perm-launch
  if echo "$FOC" | grep -qiE "permissioncontroller|GrantPermissions"; then warn "Permission prompts at launch" "asks for a permission as soon as it opens (of $(echo $RT | wc -w) it declares)" "Ask only when the user taps the feature that needs it, and explain why first."; adb shell input keyevent KEYCODE_BACK; else ok "Permission prompts at launch" "does not ask for permissions right at the start"; fi
  timeout 150 adb shell monkey -p "$PKG" --throttle 100 --pct-syskeys 0 -s 23 150 >/dev/null 2>&1; adb shell pkill monkey >/dev/null 2>&1
  probe "Permissions refused" "no crash with all $(echo $RT | wc -w) runtime permission(s) refused" "Check the grant result (checkSelfPermission / the permission launcher result) and show a friendly explanation when it is denied."
fi

prog "E. Network"
# ===== E. Network =====
adb logcat -c; timeout 15 adb emu network speed edge >/dev/null 2>&1; timeout 15 adb emu network delay gprs >/dev/null 2>&1
adb shell pm clear "$PKG" >/dev/null 2>&1; launch; sleep 8
timeout 150 adb shell monkey -p "$PKG" --throttle 150 --pct-syskeys 0 -s 24 100 >/dev/null 2>&1; adb shell pkill monkey >/dev/null 2>&1
probe "Very slow internet (2G speed)" "no crash on a slow connection" "Show a loading state, use time-outs, and never block the main thread waiting for the network."
timeout 15 adb emu network speed full >/dev/null 2>&1; timeout 15 adb emu network delay none >/dev/null 2>&1
adb logcat -c; launch; sleep 2
( for i in 1 2 3 4 5; do adb shell cmd connectivity airplane-mode enable >/dev/null 2>&1; sleep 3; adb shell cmd connectivity airplane-mode disable >/dev/null 2>&1; sleep 3; done ) &
NETPID=$!
timeout 150 adb shell monkey -p "$PKG" --throttle 150 --pct-syskeys 0 -s 25 150 >/dev/null 2>&1; adb shell pkill monkey >/dev/null 2>&1
wait $NETPID 2>/dev/null; adb shell cmd connectivity airplane-mode disable >/dev/null 2>&1; sleep 2
probe "Internet cuts in and out" "no crash while the connection keeps dropping" "Handle failed requests with retries and a message; check connectivity changes with a network callback."
adb logcat -c; launch; sleep 2; adb shell svc wifi disable >/dev/null 2>&1; sleep 2; adb shell svc data enable >/dev/null 2>&1; sleep 3; adb shell svc wifi enable >/dev/null 2>&1; sleep 3
probe "Wi-Fi to mobile data switch" "no crash when switching network type" "Do not tie a long request to one network: retry on failure."

prog "F. Lifecycle"
# ===== F. Lifecycle =====
adb logcat -c
for r in 1 2 3 0; do adb shell settings put system user_rotation $r; sleep 2; done
probe "Rotate through all 4 directions" "no crash turning the phone all the way round" "Handle configuration changes (or lock the orientation) and keep state in a ViewModel or onSaveInstanceState."
adb logcat -c; adb shell am force-stop "$PKG"; sleep 1; launch; sleep 4
probe "Swiped away from recents, reopened" "reopens normally" "Do not depend on state that only lives in memory."
adb logcat -c; adb shell input keyevent KEYCODE_HOME; sleep 2; adb shell input keyevent 26; sleep 2; adb shell input keyevent 26; sleep 1; adb shell wm dismiss-keyguard >/dev/null 2>&1; adb shell input keyevent 82; sleep 2; launch; sleep 3
probe "Screen locked and unlocked" "survives the screen turning off and on" "Release and re-acquire resources in onStop/onStart (camera, sensors, media)."
adb logcat -c; launch; sleep 2; timeout 15 adb emu gsm call 5551234 >/dev/null 2>&1; sleep 4; timeout 15 adb emu gsm cancel 5551234 >/dev/null 2>&1; sleep 2
probe "Incoming phone call" "survives a call arriving while it is open" "Pause audio, video and games in onPause and resume afterwards."
if [ -f old.apk ]; then
  adb shell pm uninstall "$PKG" >/dev/null 2>&1
  if adb install -r -d old.apk >/dev/null 2>&1; then
    adb shell pm clear "$PKG" >/dev/null 2>&1; launch; sleep 5; timeout 100 adb shell monkey -p "$PKG" --throttle 120 --pct-syskeys 0 -s 26 60 >/dev/null 2>&1; adb shell pkill monkey >/dev/null 2>&1
    adb logcat -c
    if adb install -r "$APK" >/dev/null 2>&1; then launch; sleep 6; probe "Upgrade from the old version" "updating over the old version keeps working" "Migrate saved data in code (database version / preferences keys) and test updates from every old version."
    else bad "Upgrade from the old version" "the new APK could not be installed over the old one" "Keep the same package name and signing key, and a higher versionCode."; fi
    adb logcat -c
    if adb install -r -d old.apk >/dev/null 2>&1; then launch; sleep 5; probe "Going back to the old version" "downgrade runs without crashing" "Newer data formats may not load in older versions: keep them backward compatible if you allow downgrades."
    else ok "Going back to the old version" "Android refused the downgrade (normal)"; fi
    adb install -r -d "$APK" >/dev/null 2>&1
  else ok "Upgrade from the old version" "skipped (old APK would not install)"; fi
else ok "Upgrade from the old version" "skipped (give apk_url_old to test updates)"; fi
python3 scripts/manifest_info.py "$APK" > /tmp/minfo.txt 2>/dev/null
LNK=$(grep '^DEEPLINK|' /tmp/minfo.txt | cut -d'|' -f2)
if [ -n "$LNK" ]; then
  adb logcat -c; for u in $LNK; do adb shell am start -a android.intent.action.VIEW -d "$u" "$PKG" >/dev/null 2>&1; sleep 3; done
  probe "Opens from links (deep links)" "handled $(echo $LNK | wc -w) link(s) without crashing, e.g. $(echo $LNK | cut -d' ' -f1)" "Validate every value coming from a link before using it and handle missing parts."
else ok "Opens from links (deep links)" "the app declares no links to test"; fi
DBG=$(grep '^DEBUGACT|' /tmp/minfo.txt | cut -d'|' -f2 | head -2 | tr '\n' ' ')
[ -n "$DBG" ] && warn "Debug screens left in" "open screen(s) with test-like names: $DBG" "Remove debug or test screens from release builds, or set them to exported=false." || ok "Debug screens left in" "none found"
if grep -q '^HOME|1' /tmp/minfo.txt; then
  adb logcat -c; adb shell cmd package set-home-activity "$PKG/${ACT#*/}" >/dev/null 2>&1; adb shell input keyevent KEYCODE_HOME; sleep 3; shot 2h-launcher
  probe "Works as the home screen (launcher)" "set as home, Home button works, no crash" "Handle the HOME intent in a singleTask/singleInstance activity and recover from being relaunched."
fi

prog "G. Performance and size"
# ===== G. Performance and size =====
TS=""; N=0; SUM=0
for i in 1 2 3 4 5; do adb shell am force-stop "$PKG"; sleep 1; t=$(totaltime "$(amstart)"); [ -n "$t" ] && { SUM=$((SUM+t)); N=$((N+1)); TS="$TS $t"; }; sleep 2; done
if [ "$N" -gt 0 ]; then AVG=$((SUM/N)); [ "$AVG" -gt 3000 ] && warn "Cold start (average of $N)" "$AVG ms (runs:$TS)" "Defer work out of onCreate, trim libraries that start at launch, and show the first screen quickly." || ok "Cold start (average of $N)" "$AVG ms (runs:$TS)"; fi
adb shell input keyevent KEYCODE_HOME; sleep 2; WARM=$(amstart); st=$(echo "$WARM" | sed -n 's/.*LaunchState: *\([A-Z]*\).*/\1/p'); wt=$(totaltime "$WARM"); [ -n "$wt" ] && ok "Warm start" "${wt} ms (${st:-WARM})"
M1=""; for i in $(seq 1 12); do launch; sleep 2; adb shell input keyevent KEYCODE_HOME; sleep 1; if [ $i = 2 ]; then M1=$(adb shell dumpsys meminfo "$PKG" | grep -m1 "TOTAL" | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+$/){print $i; exit}}'); fi; done
launch; sleep 3; M2=$(adb shell dumpsys meminfo "$PKG" | grep -m1 "TOTAL" | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+$/){print $i; exit}}')
if [ -n "$M1" ] && [ -n "$M2" ]; then G=$(( (M2-M1)/1024 )); [ "$G" -gt 60 ] && warn "Memory leak check" "memory grew by $G MB after 12 open/close cycles ($((M1/1024)) to $((M2/1024)) MB)" "Look for leaked Activities: static references, listeners never removed, Handlers and coroutines that outlive the screen." || ok "Memory leak check" "memory changed by $G MB after 12 open/close cycles"; fi
PID=$(adb shell pidof "$PKG" | tr -d '\r' | awk '{print $1}')
if [ -n "$PID" ]; then TH=$(adb shell ls /proc/$PID/task 2>/dev/null | wc -l); [ "$TH" -gt 120 ] && warn "Threads" "$TH threads running" "Use a shared thread pool or coroutines instead of creating many threads." || ok "Threads" "$TH threads running"; fi
if [ $DEBUGGABLE = 1 ]; then
  DS=$(adb shell run-as "$PKG" du -sk . 2>/dev/null | awk '{print $1}'); [ -n "$DS" ] && ok "Storage used by the app" "${DS} KB of saved data"
  PT=$(adb shell run-as "$PKG" sh -c 'cat shared_prefs/*.xml 2>/dev/null' | grep -ciE "password|passwd|secret|token|api[_-]?key")
  [ "${PT:-0}" -gt 0 ] && warn "Saved data in plain text" "$PT saved value(s) look like passwords or tokens stored unencrypted" "Keep secrets in the Android Keystore or EncryptedSharedPreferences, not in normal preferences." || ok "Saved data in plain text" "no passwords or tokens found in saved preferences"
fi
python3 - "$APK" > /tmp/sizes.txt <<'PY'
import sys,zipfile
z=zipfile.ZipFile(sys.argv[1]); cat={'code (dex)':0,'native libraries':0,'images':0,'other resources':0,'assets':0,'other':0}; big=[]
for i in z.infolist():
    n=i.filename; s=i.compress_size
    if n.endswith('.dex'): k='code (dex)'
    elif n.startswith('lib/'): k='native libraries'
    elif n.startswith('assets/'): k='assets'
    elif n.startswith('res/') and n.lower().endswith(('.png','.jpg','.jpeg','.webp','.gif')): k='images'
    elif n.startswith('res/') or n=='resources.arsc': k='other resources'
    else: k='other'
    cat[k]+=s; big.append((s,n))
tot=sum(cat.values()) or 1
print(' | '.join(f"{k} {v/1048576:.1f} MB" for k,v in sorted(cat.items(),key=lambda x:-x[1]) if v>20000))
print(max(cat,key=cat.get), round(100*max(cat.values())/tot))
print(', '.join(f"{n.split('/')[-1]} {s/1048576:.1f} MB" for s,n in sorted(big,reverse=True)[:3]))
PY
SZ1=$(sed -n 1p /tmp/sizes.txt); SZ2=$(sed -n 2p /tmp/sizes.txt); SZ3=$(sed -n 3p /tmp/sizes.txt)
LARGEST=${SZ2% *}; PCT=${SZ2##* }
if [ "$LARGEST" = "images" ] && [ "$PCT" -gt 40 ]; then warn "What makes the APK big" "$SZ1. Biggest files: $SZ3" "Convert PNG/JPG to WebP, remove unused images, and enable resource shrinking (shrinkResources true, minifyEnabled true)."
elif [ "$LARGEST" = "native libraries" ] && [ "$PCT" -gt 60 ]; then warn "What makes the APK big" "$SZ1. Biggest files: $SZ3" "Ship an app bundle (.aab) so each phone only gets its own CPU type, or use abiFilters."
else ok "What makes the APK big" "$SZ1. Biggest files: $SZ3"; fi

prog "H. Security at run time"
# ===== H. Security at run time =====
launch; sleep 2
adb exec-out screencap -p > /tmp/secure.png 2>/dev/null
M=$(convert /tmp/secure.png -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null)
if [ -z "$M" ]; then ok "Screenshot protection" "could not check on this emulator"
elif [ "$M" = "0" ]; then ok "Screenshot protection" "the screen is blocked from screenshots (FLAG_SECURE). Good for banking or private screens, but this also stops test screenshots."
else ok "Screenshot protection" "screenshots are allowed. If the app shows passwords, payments or private data, consider FLAG_SECURE on those screens."; fi
LK=$(adb logcat -d 2>/dev/null | grep -iE "(password|passwd|secret|api[_-]?key|bearer|authorization)[\"']? *[=:]" | grep -v "$PKG.*Resources" | head -3 | cut -c1-140)
[ -n "$LK" ] && warn "Sensitive data in the log" "log lines that look like secrets: $(echo "$LK" | head -1)" "Never log passwords, tokens or personal data. Remove those Log calls (or strip them in release with R8)." || ok "Sensitive data in the log" "no passwords or keys seen in the app log"
SV=$("$BT/apksigner" verify -v "$APK" 2>&1)
SCH=""; for k in v1 v2 v3 v4; do echo "$SV" | grep -qi "Verified using $k scheme.*: true" && SCH="$SCH $k"; done
if echo "$SCH" | grep -qE "v2|v3"; then ok "Signing scheme" "signed with:$SCH"; else warn "Signing scheme" "signed with:${SCH:- unknown}. Only v1 is weak" "Sign with v2 or v3 (the default in modern Gradle and apksigner)."; fi
if [ -n "$EXPECTED_SHA256" ]; then
  GOT=$(echo "$SIGFULL" | grep -i "SHA-256 digest" | head -1 | awk '{print tolower($NF)}')
  [ "$GOT" = "$(echo "$EXPECTED_SHA256" | tr 'A-F' 'a-f' | tr -d ': ')" ] && ok "Signature matches the expected one" "same signing key as your reference" || bad "Signature matches the expected one" "the signing key is different from the one you expected ($GOT)" "This APK may be modified or repackaged. Rebuild it from your own source and keys."
fi

prog "I. Input: gestures, keys, gamepad"
# ===== I. Input: gestures, keys, gamepad =====
adb logcat -c; launch; sleep 2
adb shell input swipe 540 1200 540 1200 2500; adb shell input swipe 200 1500 900 600 600; adb shell input swipe 900 600 200 1500 150
for i in 1 2 3 4 5 6 7 8; do adb shell input tap 540 1200; done
adb shell input keyevent 96 97 99 100 108 19 20 21 22 23 4 >/dev/null 2>&1; launch; sleep 1
adb shell input gamepad keyevent 96 >/dev/null 2>&1
adb shell input keyevent 29 30 31 32 62 66 111 >/dev/null 2>&1
probe "Touch holds, drags, keyboard and gamepad keys" "no crash with long press, fast drags, key presses and gamepad buttons" "Check key and motion handling for unexpected values (null, repeat counts) and for events arriving in odd orders."

reset_all
launch; sleep 2
