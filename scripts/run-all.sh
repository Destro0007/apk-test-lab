#!/usr/bin/env bash
# usage: run-all.sh <taps> <expect>
TAPS="$1"; EXPECT="$2"
if [ -f old.apk ]; then LIGHT=1 bash scripts/test.sh old.apk out-old "" "" >/dev/null 2>&1; fi
bash scripts/test.sh app.apk out "$TAPS" "$EXPECT"
if [ -f old.apk ] && [ -f out-old/metrics.txt ]; then python3 scripts/compare.py out-old/metrics.txt out/metrics.txt | tee out/compare.md; fi
exit 0
