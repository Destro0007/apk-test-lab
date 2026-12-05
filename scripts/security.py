#!/usr/bin/env python3
"""Static security scan of an APK. Prints lines: STATUS|check|detail|how to fix  (STATUS = OK, WARN, BAD)"""
import sys, zipfile, re, subprocess, glob, os
apk = sys.argv[1]
bt = sorted(glob.glob(os.environ.get('ANDROID_HOME', '') + '/build-tools/*'))[-1]
def out(s, c, d, f=''): print(f"{s}|{c}|{d}|{f}")

# ---- manifest tree from aapt xmltree ----
xml = subprocess.run([bt + '/aapt', 'dump', 'xmltree', apk, 'AndroidManifest.xml'], capture_output=True, text=True).stdout
root = []; stack = []
for line in xml.splitlines():
    m = re.match(r'^(\s*)E: (\S+)', line)
    if m:
        node = {'indent': len(m.group(1)), 'name': m.group(2), 'attrs': {}, 'kids': []}
        while stack and stack[-1]['indent'] >= node['indent']: stack.pop()
        (stack[-1]['kids'] if stack else root).append(node); stack.append(node); continue
    m = re.match(r'^\s*A: (?:android:)?([\w.]+)(?:\([^)]*\))?=(.*)$', line)
    if m and stack:
        v = m.group(2).strip()
        if '(type 0x12)' in v: v = 'true' if v.endswith('0xffffffff') or v.endswith('0x1') else 'false'
        else:
            q = re.match(r'^"(.*?)"', v); v = q.group(1) if q else v
        stack[-1]['attrs'][m.group(1)] = v
def walk(n):
    yield n
    for k in n['kids']: yield from walk(k)
nodes = [x for r in root for x in walk(r)]
app = next((n for n in nodes if n['name'] == 'application'), {'attrs': {}, 'kids': []})
ab = app['attrs'].get('allowBackup')
if ab in (None, 'true'): out('WARN', 'Security: backup', 'allowBackup is on, so app data can be copied out with adb backup', 'Add android:allowBackup="false" to the <application> tag (or define backup rules).')
else: out('OK', 'Security: backup', 'app data backup is off')
if app['attrs'].get('usesCleartextTraffic') == 'true': out('WARN', 'Security: cleartext traffic', 'the app allows plain http', 'Remove android:usesCleartextTraffic="true" and use https.')
else: out('OK', 'Security: cleartext traffic', 'plain http not forced on')
exp = []
for n in nodes:
    if n['name'] in ('activity', 'service', 'receiver', 'provider', 'activity-alias') and n['attrs'].get('exported') == 'true' and not n['attrs'].get('permission'):
        is_launcher = any('MAIN' in str(a.get('attrs', {}).get('name', '')) for k in n['kids'] for a in walk(k))
        if n['name'] in ('activity', 'activity-alias') and is_launcher: continue
        exp.append(n['name'] + ' ' + n['attrs'].get('name', '?').split('.')[-1])
if exp: out('WARN', 'Security: exported components', f"{len(exp)} open to other apps with no permission: " + ', '.join(exp[:4]), 'Set android:exported="false", or protect it with android:permission.')
else: out('OK', 'Security: exported components', 'nothing open to other apps except the launcher')

# ---- secrets and http links inside the APK ----
pats = {
 'AWS access key': (rb'AKIA[0-9A-Z]{16}', 'BAD'),
 'Private key': (rb'-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----', 'BAD'),
 'GitHub token': (rb'gh[pousr]_[A-Za-z0-9]{36,}', 'BAD'),
 'Slack token': (rb'xox[baprs]-[A-Za-z0-9-]{10,}', 'BAD'),
 'OpenAI/OpenRouter style key': (rb'sk-(?:or-v1-|proj-)?[A-Za-z0-9_-]{32,}', 'BAD'),
 'Google API key': (rb'AIza[0-9A-Za-z_-]{35}', 'WARN'),
}
found = {}; urls = set()
ignore = ('schemas.android.com', 'www.w3.org', 'xmlpull.org', 'www.apache.org', 'localhost', '127.0.0.1', '10.0.2.2', 'ns.adobe.com', 'java.sun.com', 'xml.org', 'www.example.com', 'schemas.microsoft.com', 'purl.org', 'www.iana.org', 'slf4j.org', 'www.slf4j.org', 'developer.android.com', 'www.eclipse.org', 'jakarta.ee', 'www.ietf.org', 'bugs.', 'github.com', 'creativecommons.org', 'www.unicode.org', 'www.opensource.org', 'tools.ietf.org', 'java.net', 'xmlpull', 'apache.org', 'www.gnu.org', 'oss.sonatype.org', 'issuetracker.google.com', 'crbug.com', 'goo.gl', 'g.co', 'support.google.com')
try:
    z = zipfile.ZipFile(apk)
    for i in z.infolist():
        if i.file_size > 40_000_000 or not re.search(r'\.(dex|arsc|xml|json|txt|properties|js|html)$|^assets/', i.filename): continue
        data = z.read(i.filename)
        for k, (p, sev) in pats.items():
            for mm in re.finditer(p, data):
                found.setdefault(k, set()).add(mm.group(0)[:8].decode('latin1') + '…')
        if i.filename.endswith('.dex') or i.filename.startswith('assets/'):
            for mm in re.finditer(rb'http://[A-Za-z0-9._~:/?#@!$&()*+,;=%-]{4,80}', data):
                u = mm.group(0).decode('latin1')
                if not any(x in u for x in ignore): urls.add(u)
except Exception as e:
    out('OK', 'Security: secrets', f'could not scan ({e})')
bad = False
for k, vals in found.items():
    sev = pats[k][1]
    if sev == 'BAD':
        bad = True; out('BAD', 'Security: secrets', f"possible {k} found inside the APK ({', '.join(sorted(vals)[:2])})", 'Never put secrets in an app. Move them to a server you control and rotate the exposed key now.')
    else:
        out('WARN', 'Security: API key', f"{k} found inside the APK ({len(vals)})", 'This is normal for Firebase, but restrict the key to your app (package name + SHA-1) in the Google Cloud console.')
if not found: out('OK', 'Security: secrets', 'no keys, tokens or private keys found')
if urls: out('WARN', 'Security: http links', f"{len(urls)} plain-http link(s), e.g. {sorted(urls)[0][:60]}", 'Use https:// links so data cannot be read or changed on the way.')
else: out('OK', 'Security: http links', 'no plain-http links found')

# ---- extras: servers, trackers, test servers, webview, debug screens ----
try:
    z = zipfile.ZipFile(apk)
    dex = b''.join(z.read(i.filename) for i in z.infolist() if i.filename.endswith('.dex') and i.file_size < 60_000_000)
    hosts = {}
    for mm in re.finditer(rb'https?://([A-Za-z0-9.-]{4,60})', dex):
        h = mm.group(1).decode('latin1').lower()
        if any(x in h for x in ignore + ('example.com',)) or '.' not in h: continue
        hosts[h] = hosts.get(h, 0) + 1
    top = sorted(hosts, key=lambda k: -hosts[k])[:6]
    out('OK', 'Servers named in the app', ', '.join(top) if top else 'none found in the code')
    test = [h for h in hosts if re.search(r'(^|[.-])(staging|stage|dev|test|qa|sandbox|uat|local)[.-]', h) or h.endswith('.local') or re.match(r'^\d+\.\d+\.\d+\.\d+$', h)]
    if test: out('WARN', 'Test servers in the app', 'looks like a test or private server: ' + ', '.join(test[:3]), 'Make sure release builds point to your real server, not a staging or local one.')
    else: out('OK', 'Test servers in the app', 'none found')
    trackers = {'com/facebook/ads': 'Facebook Audience Network', 'com/google/android/gms/ads': 'Google AdMob', 'com/appsflyer': 'AppsFlyer', 'com/adjust/sdk': 'Adjust', 'io/branch': 'Branch', 'com/flurry': 'Flurry', 'com/mixpanel': 'Mixpanel', 'com/amplitude': 'Amplitude', 'com/google/firebase/analytics': 'Firebase Analytics', 'com/crashlytics': 'Crashlytics', 'com/unity3d/ads': 'Unity Ads', 'com/applovin': 'AppLovin', 'com/ironsource': 'ironSource', 'com/onesignal': 'OneSignal', 'com/segment/analytics': 'Segment', 'io/sentry': 'Sentry', 'com/bugsnag': 'Bugsnag', 'com/vungle': 'Vungle'}
    hit = sorted({v for k, v in trackers.items() if k.encode() in dex})
    out('OK' if not hit else 'WARN', 'Trackers and ad libraries', ', '.join(hit) if hit else 'none found', '' if not hit else 'List these in your privacy policy and the Play data-safety form, and ask for consent where the law requires it.')
    wv = []
    if b'addJavascriptInterface' in dex: wv.append('addJavascriptInterface')
    if b'setAllowUniversalAccessFromFileURLs' in dex: wv.append('allow file access from file URLs')
    if b'setJavaScriptEnabled' in dex: wv.append('JavaScript on')
    if b'onReceivedSslError' in dex: wv.append('SSL error handler (check it does not ignore errors)')
    out('WARN' if wv else 'OK', 'WebView settings', ('uses ' + ', '.join(wv)) if wv else 'no WebView risks found', 'Only enable JavaScript for pages you trust, never ignore SSL errors, and avoid addJavascriptInterface with untrusted pages.' if wv else '')
except Exception as e:
    out('OK', 'Servers named in the app', f'could not scan ({e})')
