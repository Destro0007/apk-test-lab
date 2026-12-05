#!/usr/bin/env python3
"""Builds a self-contained results web page. usage: make_html.py <outdir> <outfile>"""
import sys, os, re, base64, html, glob
out, dest = sys.argv[1], sys.argv[2]
md = open(os.path.join(out, 'report.md'), encoding='utf-8').read() if os.path.exists(os.path.join(out, 'report.md')) else ''
def esc(s): return html.escape(s)
def inline(s):
    s = esc(s)
    s = re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', s)
    s = re.sub(r'`(.+?)`', r'<code>\1</code>', s)
    s = s.replace('&lt;br&gt;', '<br>')
    return s
body = []; lines = md.splitlines(); i = 0; cards = []
title = 'APK Test Report'; verdict = ''
while i < len(lines):
    l = lines[i]
    if l.startswith('# '): title = l[2:]; i += 1; continue
    m = re.match(r'^\| (✅|⚠️|❌|ℹ️) \| (.+?) \| (.*) \|$', l)
    if m:
        cls = {'✅': 'ok', '⚠️': 'warn', '❌': 'bad', 'ℹ️': 'ok'}[m.group(1)]
        cards.append(f'<div class="card {cls}"><div class="ic">{m.group(1)}</div><div><div class="nm">{inline(m.group(2))}</div><div class="dt">{inline(m.group(3))}</div></div></div>')
        i += 1; continue
    if l.startswith('| ') or l.startswith('|---'): i += 1; continue
    if cards: body.append('<div class="grid">' + ''.join(cards) + '</div>'); cards = []
    if l.startswith('## RESULT'): verdict = l[3:]
    elif l.startswith('### '): body.append(f'<h3>{inline(l[4:])}</h3>')
    elif l.startswith('## '): body.append(f'<h2>{inline(l[3:])}</h2>')
    elif l.startswith('- '): body.append(f'<p class="li">• {inline(l[2:])}</p>')
    elif l.startswith('<details>') or l.startswith('</details>') or l.startswith('<summary'): body.append(l)
    elif l.startswith('```'):
        j = i + 1; buf = []
        while j < len(lines) and not lines[j].startswith('```'): buf.append(lines[j]); j += 1
        body.append('<pre>' + esc('\n'.join(buf)) + '</pre>'); i = j
    elif l.strip(): body.append(f'<p>{inline(l)}</p>')
    i += 1
if cards: body.append('<div class="grid">' + ''.join(cards) + '</div>')
shots = []
for f in sorted(glob.glob(os.path.join(out, '*.png'))):
    n = os.path.basename(f)
    if n in ('overview.png', 'old-01.png', 'diff-01.png'): continue
    shots.append(f'<figure><img src="data:image/png;base64,{base64.b64encode(open(f,"rb").read()).decode()}"><figcaption>{esc(n[:-4])}</figcaption></figure>')
slider = ''
oldp, newp = os.path.join(out, 'old-01.png'), os.path.join(out, '01-opened.png')
if os.path.exists(oldp) and os.path.exists(newp):
    b = lambda p: base64.b64encode(open(p, 'rb').read()).decode()
    slider = f'''<h2>First screen: old vs new</h2><div style="position:relative;width:300px;max-width:100%"><img id="nw" style="width:100%;display:block" src="data:image/png;base64,{b(newp)}"><div id="ol" style="position:absolute;inset:0;overflow:hidden;width:50%"><img style="width:300px;max-width:none;display:block" src="data:image/png;base64,{b(oldp)}"></div></div><input type="range" min="0" max="100" value="50" style="width:300px" oninput="document.getElementById('ol').style.width=this.value+'%'"><p class="li">Left of the line = old version, right = new version. Drag the slider.</p>'''
vids = [os.path.basename(f) for f in sorted(glob.glob(os.path.join(out, 'video-*.mp4')))]
vcls = 'bad' if 'FAIL' in verdict else ('warn' if 'warning' in verdict else 'ok')
page = f'''<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{esc(title)}</title>
<style>body{{font-family:system-ui,sans-serif;background:#101418;color:#e8edf2;margin:0;padding:18px;max-width:1100px;margin:auto}}
h1{{margin:.2em 0}}h2{{margin-top:1.6em;border-bottom:1px solid #2a323b;padding-bottom:6px}}h3{{color:#ff9a9a}}
.verdict{{display:inline-block;padding:8px 16px;border-radius:10px;font-weight:700;font-size:1.1em;margin:8px 0}}
.verdict.ok{{background:#0e3b2e;color:#6df2c0}}.verdict.warn{{background:#41330c;color:#ffd166}}.verdict.bad{{background:#4a1616;color:#ff8a8a}}
.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:10px;margin:10px 0}}
.card{{display:flex;gap:10px;background:#1a2027;border-radius:12px;padding:12px;border-left:5px solid #2a323b}}
.card.ok{{border-color:#2fbf8f}}.card.warn{{border-color:#ffb020}}.card.bad{{border-color:#ff5c5c}}
.ic{{font-size:1.3em}}.nm{{font-weight:600}}.dt{{color:#aeb9c4;font-size:.92em;margin-top:3px}}code,pre{{background:#0b0f13;border-radius:6px}}code{{padding:1px 5px}}
pre{{padding:10px;overflow:auto;font-size:.8em}}.li{{margin:3px 0}}figure{{margin:0}}figure img{{width:170px;border-radius:10px;border:1px solid #2a323b}}
figcaption{{font-size:.75em;color:#8f9ba7;text-align:center}}.shots{{display:flex;flex-wrap:wrap;gap:12px}}video{{max-width:100%;width:320px;border-radius:10px;margin:6px}}</style></head><body>
<h1>{esc(title)}</h1><div class="verdict {vcls}">{esc(verdict) or 'Result'}</div>
{''.join(body)}
{slider}<h2>Screenshots</h2><div class="shots">{''.join(shots)}</div>
{('<h2>Video</h2>' + ''.join(f'<video controls src="{v}"></video>' for v in vids) + '<p class="li">(the video files sit next to this page in the downloaded zip)</p>') if vids else ''}
</body></html>'''
open(dest, 'w', encoding='utf-8').write(page)
