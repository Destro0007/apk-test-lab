#!/usr/bin/env python3
"""Combines per-Android-version results. usage: aggregate.py <artifacts_dir> <outdir>  -> matrix.md, badge svg, status"""
import sys, os, glob, json
art, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
rows = []
for d in sorted(glob.glob(os.path.join(art, 'report-api*')), key=lambda p: int(p.rsplit('api', 1)[1])):
    m = {}
    mp = os.path.join(d, 'metrics.txt')
    if os.path.exists(mp):
        for l in open(mp):
            if '=' in l: k, v = l.rstrip('\n').split('=', 1); m[k] = v
    rows.append((d.rsplit('api', 1)[1], m))
names = {'29': 'Android 10', '30': 'Android 11', '31': 'Android 12', '32': 'Android 12L', '33': 'Android 13', '34': 'Android 14', '35': 'Android 15', '36': 'Android 16'}
res = [m.get('RESULT', 'FAIL') for _, m in rows] or ['FAIL']
worst = 'FAIL' if 'FAIL' in res else ('WARN' if 'WARN' in res else 'PASS')
lines = ['## Results on each Android version', '', '| Android | Result | Problems | Warnings | Start | Memory |', '|---|---|---|---|---|---|']
icon = {'PASS': '✅ PASS', 'WARN': '⚠️ PASS with warnings', 'FAIL': '❌ FAIL'}
for api, m in rows:
    cs = (m.get('COLD_MS') or '?'); mem = m.get('MEM_KB')
    lines.append(f"| {names.get(api, 'API ' + api)} (API {api}) | {icon.get(m.get('RESULT'), '❌ FAIL')} | {m.get('FAILS', '?')} | {m.get('WARNS', '?')} | {cs} ms | {int(mem)//1024 if mem and mem.isdigit() else '?'} MB |")
open(os.path.join(out, 'matrix.md'), 'w').write('\n'.join(lines) + '\n')
color = {'PASS': '#2fbf8f', 'WARN': '#e0a21b', 'FAIL': '#e05252'}[worst]
txt = {'PASS': 'passing', 'WARN': 'passing, warnings', 'FAIL': 'failing'}[worst]
lw = 78; rw = 14 + 6 * len(txt)
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{lw+rw}" height="20" role="img" aria-label="APK tests: {txt}"><linearGradient id="s" x2="0" y2="100%"><stop offset="0" stop-color="#bbb" stop-opacity=".1"/><stop offset="1" stop-opacity=".1"/></linearGradient><clipPath id="r"><rect width="{lw+rw}" height="20" rx="3" fill="#fff"/></clipPath><g clip-path="url(#r)"><rect width="{lw}" height="20" fill="#555"/><rect x="{lw}" width="{rw}" height="20" fill="{color}"/><rect width="{lw+rw}" height="20" fill="url(#s)"/></g><g fill="#fff" text-anchor="middle" font-family="Verdana,sans-serif" font-size="11"><text x="{lw//2}" y="14">APK tests</text><text x="{lw+rw//2}" y="14">{txt}</text></g></svg>'''
open(os.path.join(out, 'status.svg'), 'w').write(svg)
open(os.path.join(out, 'worst.txt'), 'w').write(worst)
print(worst)
