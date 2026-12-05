#!/usr/bin/env python3
"""Optional AI advice. Needs the OPENROUTER_API_KEY secret. usage: ai_help.py <report.md> <out.md>"""
import sys, os, json, urllib.request
key = os.environ.get('OPENROUTER_API_KEY', '')
if not key: sys.exit(0)
report = open(sys.argv[1], encoding='utf-8').read()[:9000]
prompt = ("You are an Android developer coach. Below is an automated test report for an Android app. "
 "1) Explain each failure and warning in simple words and give a short code fix. "
 "2) Suggest the 3 most valuable improvements. 3) Write a 2-sentence Google Play short description for the app. "
 "Be concise, use markdown, and do not invent facts that are not in the report.\n\n" + report)
req = urllib.request.Request('https://openrouter.ai/api/v1/chat/completions', method='POST',
    headers={'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'},
    data=json.dumps({'model': os.environ.get('AI_MODEL', 'openrouter/auto'), 'messages': [{'role': 'user', 'content': prompt}]}).encode())
try:
    r = json.load(urllib.request.urlopen(req, timeout=90))
    txt = r['choices'][0]['message']['content']
    open(sys.argv[2], 'w', encoding='utf-8').write('## AI advice\n\n' + txt + '\n')
except Exception as e:
    open(sys.argv[2], 'w').write(f'## AI advice\n\nCould not get advice ({e}).\n')
