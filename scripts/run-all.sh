#!/usr/bin/env bash
# usage: run-all.sh <taps> <expect>
TAPS="$1"; EXPECT="$2"; STEPS="$3"
# on push runs there is no input: use tests/steps.txt when it exists
[ -z "$STEPS" ] && [ -f tests/steps.txt ] && STEPS="tests/steps.txt"
export STEPS
if [ -f old.apk ]; then LIGHT=1 bash scripts/test.sh old.apk out-old "" "" >/dev/null 2>&1; fi
timeout 1500 bash scripts/test.sh app.apk out "$TAPS" "$EXPECT"
[ -f out/metrics.txt ] || printf "RESULT=FAIL\nFAILS=1\nWARNS=0\n" > out/metrics.txt
grep -q "RESULT:" out/report.md 2>/dev/null || echo "## RESULT: FAIL (the test run did not finish: see the last row above)" >> out/report.md
if [ -f old.apk ] && [ -f out-old/metrics.txt ]; then python3 scripts/compare.py out-old/metrics.txt out/metrics.txt | tee out/compare.md; fi
exit 0
