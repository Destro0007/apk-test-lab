#!/usr/bin/env python3
# usage: tap.py <ui.xml> <regex>  -> prints "x y" of the first node whose text/desc matches, or nothing
import re, sys, xml.etree.ElementTree as ET
try:
    root = ET.parse(sys.argv[1]).getroot()
except Exception:
    sys.exit(0)
rx = re.compile(sys.argv[2], re.I)
for n in root.iter("node"):
    if any(rx.search(x.strip()) for x in ((n.get("text") or ""), (n.get("content-desc") or "")) if x.strip()):
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", n.get("bounds") or "")
        if m:
            a, b, c, d = map(int, m.groups())
            print((a + c) // 2, (b + d) // 2)
            break
