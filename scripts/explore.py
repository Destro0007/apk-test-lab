#!/usr/bin/env python3
"""Auto-explore: taps through the app's buttons and writes a starter steps file. usage: explore.py <package> <outfile>"""
import subprocess, sys, time, re, xml.etree.ElementTree as ET
pkg, outfile = sys.argv[1], sys.argv[2]
SKIP = re.compile(r'delete|remove|log ?out|sign ?out|pay|buy|purchase|send|install|uninstall|reset|clear|erase|format|crash|exit|quit|close', re.I)
def adb(*a):
    try:
        return subprocess.run(['adb', *a], capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=30).stdout
    except Exception:
        return ''
def dump():
    for _ in range(3):
        adb('shell', 'rm', '-f', '/sdcard/ui.xml'); adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml')
        x = adb('exec-out', 'cat', '/sdcard/ui.xml')
        if x.strip().startswith('<?xml'):
            try: return ET.fromstring(x)
            except Exception: pass
        time.sleep(1)
    return None
def label(n):
    t = (n.get('text') or n.get('content-desc') or '').strip()
    if not t:
        for c in n.iter('node'):
            t = (c.get('text') or c.get('content-desc') or '').strip()
            if t: break
    return t
def center(n):
    m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds', ''))
    if not m: return None
    a, b, c, d = map(int, m.groups()); return (a + c) // 2, (b + d) // 2
def items(root):
    res = []
    for n in root.iter('node'):
        if n.get('package') != pkg or n.get('clickable') != 'true' or n.get('class', '').endswith('EditText'): continue
        l = label(n)
        if l and len(l) < 40 and center(n): res.append((l, center(n)))
    return res
def texts(root):
    return [t for t in ((n.get('text') or '').strip() for n in root.iter('node') if n.get('package') == pkg) if t]
def front(): return pkg in adb('shell', 'dumpsys', 'window')[adb('shell', 'dumpsys', 'window').find('mCurrentFocus'):][:200]
def launch(): adb('shell', 'monkey', '-p', pkg, '-c', 'android.intent.category.LAUNCHER', '1'); time.sleep(4)
launch()
root = dump()
steps = []; seen = set()
if root is None:
    open(outfile, 'w').write('# Could not read the screen (it keeps changing), so no steps were generated.\n'); sys.exit(0)
t0 = texts(root)
if t0: steps.append('expect ' + t0[0])
for _ in range(14):
    root = dump()
    if root is None: break
    cand = [(l, xy) for l, xy in items(root) if l not in seen and not SKIP.search(l)]
    if not cand: break
    l, (x, y) = cand[0]; seen.add(l)
    before = set(texts(root))
    adb('shell', 'input', 'tap', str(x), str(y)); time.sleep(1.5)
    if not front():
        launch(); continue
    new = dump()
    if new is None: steps.append('tap ' + l); continue
    after = set(texts(new))
    steps.append('tap ' + l)
    if after != before:
        added = [t for t in texts(new) if t not in before]
        if added: steps.append('expect ' + added[0])
    if after - before and len(after ^ before) > 3:
        adb('shell', 'input', 'keyevent', 'KEYCODE_BACK'); time.sleep(1)
        if not front(): launch()
hdr = ['# Starter steps written automatically by exploring the app.',
       '# Edit them: remove steps you do not need, add "type ..." steps for text fields,',
       '# and keep them as tests/steps.txt in your repo. Buttons with words like delete, pay or send were skipped.', '']
open(outfile, 'w').write('\n'.join(hdr + steps) + '\n')
print(f'{len(steps)} step(s) written')
