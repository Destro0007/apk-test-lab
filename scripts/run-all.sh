#!/usr/bin/env bash
# usage: run-all.sh <taps> <expect>
TAPS="$1"; EXPECT="$2"; STEPS="$3"
# on push runs there is no input: use tests/steps.txt when it exists
[ -z "$STEPS" ] && [ -f tests/steps.txt ] && STEPS="tests/steps.txt"
export STEPS
if [ -f old.apk ]; then LIGHT=1 bash scripts/test.sh old.apk out-old "" "" >/dev/null 2>&1; fi
timeout 3000 bash scripts/test.sh app.apk out "$TAPS" "$EXPECT"
[ -f out/metrics.txt ] || printf "RESULT=FAIL\nFAILS=1\nWARNS=0\n" > out/metrics.txt
grep -q "RESULT:" out/report.md 2>/dev/null || echo "## RESULT: FAIL (the test run did not finish: see the last row above)" >> out/report.md
if [ -f old.apk ] && [ -f out-old/metrics.txt ]; then
  python3 scripts/compare.py out-old/metrics.txt out/metrics.txt > out/compare.md
  if [ -f out-old/01-opened.png ] && [ -f out/01-opened.png ]; then
    cp out-old/01-opened.png out/old-01.png
    AE=$(compare -metric AE -fuzz 10% out/old-01.png out/01-opened.png out/diff-01.png 2>&1 | grep -oE "^[0-9]+" | head -1)
    TOT=$(identify -format "%[fx:w*h]" out/01-opened.png 2>/dev/null)
    if [ -n "$AE" ] && [ -n "$TOT" ]; then
      PCT=$(awk "BEGIN{printf \"%.1f\", $AE*100/$TOT}")
      { echo; echo "### First screen, old vs new"; echo; echo "$PCT% of the pixels changed (red = different). Move the slider in report.html to compare."; } >> out/compare.md
    fi
  fi
  cat out/compare.md
fi
exit 0
