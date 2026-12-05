#!/usr/bin/env python3
"""AI code helper. Reads your source files, the latest test report and your instruction, asks an AI model for changes,
and writes the changed files. usage: ai_fix.py <instruction_file> <report_file_or_-> <source_glob> <summary_out>
Keys (repository secrets): ANTHROPIC_API_KEY, OPENAI_API_KEY or OPENROUTER_API_KEY (first one found is used).
Test mode: set AI_FAKE_RESPONSE=<file> to skip the network and use that text as the model answer."""
import sys, os, re, glob, json, urllib.request
instr = open(sys.argv[1], encoding='utf-8').read().strip()
rep = open(sys.argv[2], encoding='utf-8').read()[:9000] if sys.argv[2] != '-' and os.path.exists(sys.argv[2]) else ''
globs = [g.strip() for g in sys.argv[3].split(',') if g.strip()]
summary_out = sys.argv[4]
SKIP = ('.git/', 'build/', 'node_modules/', '.png', '.jpg', '.webp', '.apk', '.jar', '.so', '.keystore', '.jks')
files = {}
total = 0
for g in globs:
    for f in sorted(glob.glob(g, recursive=True)):
        if os.path.isdir(f) or any(x in f for x in SKIP) or '..' in f: continue
        try: t = open(f, encoding='utf-8').read()
        except Exception: continue
        if total + len(t) > 60000: break
        files[f] = t; total += len(t)
if not files: print('No source files matched: ' + sys.argv[3]); sys.exit(2)
prompt = ("You are a careful Android developer. Change the project below as requested.\n"
 "Rules: change only what is needed. Reply with ONLY the files you changed or created, each as a block that starts with a line exactly like\n"
 "=== FILE: path/to/file ===\nfollowed by the COMPLETE new file content (no diff, no markdown fences). After the files, add one line starting with SUMMARY: that says in plain words what you changed and why.\n"
 "Do not touch secrets, keystores or build output.\n\n"
 f"REQUEST:\n{instr}\n\n" + (f"LATEST TEST REPORT (problems to fix, if relevant):\n{rep}\n\n" if rep else '') +
 "PROJECT FILES:\n" + '\n'.join(f"=== FILE: {p} ===\n{t}" for p, t in files.items()))
def post(url, headers, body):
    req = urllib.request.Request(url, method='POST', headers={**headers, 'Content-Type': 'application/json'}, data=json.dumps(body).encode())
    return json.load(urllib.request.urlopen(req, timeout=180))
fake = os.environ.get('AI_FAKE_RESPONSE')
if fake: ans = open(fake, encoding='utf-8').read(); provider = 'test mode'
elif os.environ.get('ANTHROPIC_API_KEY'):
    provider = 'Anthropic'
    r = post('https://api.anthropic.com/v1/messages', {'x-api-key': os.environ['ANTHROPIC_API_KEY'], 'anthropic-version': '2023-06-01'},
             {'model': os.environ.get('AI_MODEL') or 'claude-sonnet-4-5', 'max_tokens': 16000, 'messages': [{'role': 'user', 'content': prompt}]})
    ans = ''.join(b.get('text', '') for b in r.get('content', []))
elif os.environ.get('OPENAI_API_KEY'):
    provider = 'OpenAI'
    r = post('https://api.openai.com/v1/chat/completions', {'Authorization': 'Bearer ' + os.environ['OPENAI_API_KEY']},
             {'model': os.environ.get('AI_MODEL') or 'gpt-4o', 'messages': [{'role': 'user', 'content': prompt}]})
    ans = r['choices'][0]['message']['content']
elif os.environ.get('OPENROUTER_API_KEY'):
    provider = 'OpenRouter'
    r = post('https://openrouter.ai/api/v1/chat/completions', {'Authorization': 'Bearer ' + os.environ['OPENROUTER_API_KEY']},
             {'model': os.environ.get('AI_MODEL') or 'openrouter/auto', 'messages': [{'role': 'user', 'content': prompt}]})
    ans = r['choices'][0]['message']['content']
else:
    print('No AI key found. Add ANTHROPIC_API_KEY, OPENAI_API_KEY or OPENROUTER_API_KEY as a repository secret.'); sys.exit(3)
ms = list(re.finditer(r'^=== FILE: (.+?) ===\s*$', ans, re.M))
changed = []
for i, m in enumerate(ms):
    path = m.group(1).strip().lstrip('/')
    if '..' in path or path.startswith('.github/') or path.startswith('.git/') or re.search(r'\.(jks|keystore|apk)$', path): continue
    end = ms[i + 1].start() if i + 1 < len(ms) else len(ans)
    body = ans[m.end():end]
    body = re.sub(r'\n?SUMMARY:.*\Z', '', body, flags=re.S).strip('\n')
    body = re.sub(r'^```[a-zA-Z]*\n|\n```$', '', body.strip('\n'))
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    open(path, 'w', encoding='utf-8').write(body + '\n'); changed.append(path)
sm = re.search(r'^SUMMARY:\s*(.+)$', ans, re.M | re.S)
open(summary_out, 'w', encoding='utf-8').write(f"Changes written by {provider}:\n\n" + '\n'.join(f'- `{p}`' for p in changed) + '\n\n' + (sm.group(1).strip()[:1500] if sm else '') + '\n')
print(f'{len(changed)} file(s) changed via {provider}')
sys.exit(0 if changed else 4)
