#!/usr/bin/env python3
"""Reads the manifest. Prints: DEEPLINK|uri, HOME|1, DEBUGACT|name  (usage: manifest_info.py apk)"""
import sys, subprocess, glob, os, re
apk = sys.argv[1]
bt = sorted(glob.glob(os.environ.get('ANDROID_HOME', '') + '/build-tools/*'))[-1]
xml = subprocess.run([bt + '/aapt', 'dump', 'xmltree', apk, 'AndroidManifest.xml'], capture_output=True, text=True).stdout
infilter = None; comp = ''; seen = set()
def val(l):
    m = re.search(r'="([^"]*)"', l); return m.group(1) if m else ''
for l in xml.splitlines():
    m = re.match(r'^(\s*)E: (\S+)', l)
    if m:
        name = m.group(2)
        if name in ('activity', 'activity-alias', 'service', 'receiver', 'provider'): comp = ''
        if name == 'intent-filter': infilter = {'view': False, 'schemes': [], 'hosts': [], 'paths': []}
        elif name in ('activity', 'activity-alias', 'service', 'receiver', 'provider', 'application'):
            if infilter and infilter['view']:
                for s in infilter['schemes']:
                    if s in ('http', 'https') and not infilter['hosts']: continue
                    hosts = infilter['hosts'] or ['']
                    for h in hosts[:1]:
                        p = (infilter['paths'] or [''])[0]
                        seen.add(f"{s}://{h}{p if p.startswith('/') else ('/' + p if p else '')}")
            infilter = None
        continue
    if 'A: android:name' in l and not infilter:
        v = val(l)
        if v and re.search(r'(Debug|Test|Dev|Mock|Internal|Sandbox|Staging)', v.split('.')[-1]): comp = v
    if infilter is not None:
        if 'android.intent.action.VIEW' in l: infilter['view'] = True
        if 'android.intent.category.HOME' in l: print('HOME|1')
        if re.search(r'A: android:scheme', l): infilter['schemes'].append(val(l))
        if re.search(r'A: android:host', l): infilter['hosts'].append(val(l))
        if re.search(r'A: android:path(Prefix|Pattern)?\(', l): infilter['paths'].append(val(l).replace('.*', ''))
    if comp and 'exported' in l and ('0xffffffff' in l or '0x1' in l):
        print(f'DEBUGACT|{comp}'); comp = ''
if infilter and infilter['view']:
    for s in infilter['schemes']: seen.add(f"{s}://{(infilter['hosts'] or [''])[0]}")
for u in sorted(seen)[:6]: print('DEEPLINK|' + u)
