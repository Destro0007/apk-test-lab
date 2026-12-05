#!/usr/bin/env python3
"""Appends this run to history/history.json and writes docs/history.html with graphs. usage: history.py <artifacts_dir> <run_id> <repo>"""
import sys, os, glob, json, time, html
art, run_id, repo = sys.argv[1], sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else '')
os.makedirs('history', exist_ok=True); os.makedirs('docs', exist_ok=True)
hp = 'history/history.json'
hist = json.load(open(hp)) if os.path.exists(hp) else []
for d in glob.glob(os.path.join(art, 'report-api*')):
    m = {}
    mp = os.path.join(d, 'metrics.txt')
    if os.path.exists(mp):
        for l in open(mp):
            if '=' in l: k, v = l.rstrip('\n').split('=', 1); m[k] = v
    if not m: continue
    num = lambda k: int(m[k]) if m.get(k, '').isdigit() else None
    hist.append({'run': run_id, 'time': time.strftime('%Y-%m-%d %H:%M', time.gmtime()), 'api': d.rsplit('api', 1)[1], 'app': m.get('LABEL', '?'), 'version': m.get('VERSION', '?'),
                 'result': m.get('RESULT', '?'), 'fails': num('FAILS'), 'warns': num('WARNS'), 'cold_ms': num('COLD_MS'), 'mem_mb': (num('MEM_KB') or 0) // 1024 or None, 'size_mb': round((num('SIZE_KB') or 0) / 1024, 1) or None})
hist = hist[-400:]
json.dump(hist, open(hp, 'w'), indent=1)
def chart(title, key, items):
    pts = [(i, e[key]) for i, e in enumerate(items) if e.get(key) is not None]
    if len(pts) < 1: return f'<h3>{html.escape(title)}</h3><p>No data yet.</p>'
    W, H, P = 560, 150, 28
    mx = max(v for _, v in pts) or 1; n = max(len(items) - 1, 1)
    xy = [(P + (W - 2 * P) * i / n, H - P - (H - 2 * P) * v / mx) for i, v in pts]
    path = ' '.join(f'{x:.1f},{y:.1f}' for x, y in xy)
    dots = ''.join(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="3.5" fill="#6df2c0"><title>{html.escape(items[i]["time"])} v{html.escape(str(items[i]["version"]))}: {v}</title></circle>' for (x, y), (i, v) in zip(xy, pts))
    return f'<h3>{html.escape(title)} <small style="color:#8f9ba7">(max {mx})</small></h3><svg viewBox="0 0 {W} {H}" width="100%" style="max-width:600px;background:#1a2027;border-radius:10px"><polyline fill="none" stroke="#2fbf8f" stroke-width="2" points="{path}"/>{dots}</svg>'
apps = sorted({e['app'] for e in hist})
body = ''
for a in apps:
    for api in sorted({e['api'] for e in hist if e['app'] == a}, key=int):
        items = [e for e in hist if e['app'] == a and e['api'] == api]
        body += f'<h2>{html.escape(a)}, Android API {api} <small style="color:#8f9ba7">({len(items)} runs)</small></h2>' + chart('Start time (ms)', 'cold_ms', items) + chart('Memory at start (MB)', 'mem_mb', items) + chart('Warnings', 'warns', items) + chart('Problems', 'fails', items) + chart('APK size (MB)', 'size_mb', items)
rows = ''.join(f'<tr><td>{html.escape(e["time"])}</td><td>{html.escape(e["app"])}</td><td>{html.escape(str(e["version"]))}</td><td>API {e["api"]}</td><td>{e["result"]}</td><td>{e["fails"]}</td><td>{e["warns"]}</td><td>{e["cold_ms"]}</td></tr>' for e in reversed(hist[-40:]))
page = f'''<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Test history</title>
<style>body{{font-family:system-ui,sans-serif;background:#101418;color:#e8edf2;padding:18px;max-width:900px;margin:auto}}table{{border-collapse:collapse;width:100%;font-size:.85em}}td,th{{border-bottom:1px solid #2a323b;padding:5px 8px;text-align:left}}h2{{margin-top:1.6em;border-bottom:1px solid #2a323b}}</style>
<h1>Test history</h1><p>{len(hist)} runs recorded. Hover the dots for the version.</p>{body}<h2>Latest runs</h2><table><tr><th>When (UTC)</th><th>App</th><th>Version</th><th>Android</th><th>Result</th><th>Problems</th><th>Warnings</th><th>Start ms</th></tr>{rows}</table>'''
open('docs/history.html', 'w', encoding='utf-8').write(page)
print(len(hist), 'runs in history')
