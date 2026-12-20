# Loads the content pack that the app ships with into the server through the
# API, using the service_role key, after the DDL file has been run once in the
# SQL editor. The rows are data, so they need no paste.
#
#   python3 tool/load_pack_api.py
#
# It is safe to run again: every write is an upsert on the natural key, and the
# pack switch is ordered so the one-active-pack index is never violated.
#
# The key comes from the SUPABASE_SERVICE_ROLE environment variable; it is never
# printed. What the script prints is only counts read back from the server.

import glob
import json
import sys
import urllib.error
import urllib.request
from _key import service_key

BASE = 'https://igsypezujfzumipfncmy.supabase.co'
KEY = service_key()
H = {'apikey': KEY, 'Authorization': 'Bearer ' + KEY, 'Accept-Profile': 'v2',
     'Content-Profile': 'v2', 'Content-Type': 'application/json'}

def call(method, path, body=None, prefer=None, want_json=True):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=dict(H))
    if prefer:
        req.add_header('Prefer', prefer)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw and want_json else raw)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:400]

pack = json.load(open('/downloads/exam_night/assets/content/content_pack.json'))
questions = pack['questions']
print('pack asset:', len(questions), 'questions, version', pack['version'])

# 1) subjects first: questions point at them.
st, res = call('POST', '/rest/v1/subjects?on_conflict=id',
               [{'id': s['id'], 'name': s['name'], 'character_id': s.get('character_id') or None}
                for s in pack['subjects']],
               prefer='resolution=merge-duplicates,return=minimal', want_json=False)
print('subjects upsert:', st, res if st >= 300 else 'ok')

# 2) one active pack at a time: switch the live one off first.
st, res = call('PATCH', '/rest/v1/content_packs?is_active=eq.true', {'is_active': False},
               prefer='return=minimal', want_json=False)
print('deactivate old pack:', st, res if st >= 300 else 'ok')

st, res = call('POST', '/rest/v1/content_packs?on_conflict=version',
               {'version': pack['version'], 'label': pack['label'],
                'schema_version': pack['schema_version'], 'is_active': True,
                'published_at': pack['published_at']},
               prefer='resolution=merge-duplicates,return=minimal', want_json=False)
print('pack row upsert:', st, res if st >= 300 else 'ok')

st, rows = call('GET', '/rest/v1/content_packs?select=id,version,is_active&order=version')
print('packs now:', rows)
pack4 = next((r['id'] for r in rows if r['version'] == pack['version']), None)
pack3 = next((r['id'] for r in rows if r['version'] == 3), None)
if not pack4:
    print('no pack 4 row, stopping'); sys.exit(1)

# 3) the term-two rows move into the one pack, then the old pack can go.
if pack3:
    st, res = call('PATCH', '/rest/v1/questions?pack_id=eq.' + pack3, {'pack_id': pack4},
                   prefer='return=minimal', want_json=False)
    print('move term-two rows:', st, res if st >= 300 else 'ok')
    st, res = call('DELETE', '/rest/v1/content_packs?version=eq.3', None,
                   prefer='return=minimal', want_json=False)
    print('delete pack 3:', st, res if st >= 300 else 'ok')

# 4) the questions, in batches.
batch = 400
sent = 0
for i in range(0, len(questions), batch):
    chunk = []
    for q in questions[i:i + batch]:
        row = dict(q)
        row['pack_id'] = pack4
        chunk.append(row)
    st, res = call('POST', '/rest/v1/questions?on_conflict=id', chunk,
                   prefer='resolution=merge-duplicates,return=minimal', want_json=False)
    if st >= 300:
        print('FAILED at batch', i, st, res); sys.exit(1)
    sent += len(chunk)
    if (i // batch) % 8 == 0:
        print('  sent', sent, 'of', len(questions))
print('questions sent:', sent)

# 5) read back what the server actually holds.
def count(path):
    req = urllib.request.Request(BASE + path, headers=dict(H, **{'Prefer': 'count=exact'}))
    with urllib.request.urlopen(req, timeout=60) as r:
        cr = r.headers.get('Content-Range', '')
        return int(cr.split('/')[-1]) if '/' in cr else -1

print('total questions      :', count('/rest/v1/questions?select=id&limit=1'))
print('term 1               :', count('/rest/v1/questions?select=id&term=eq.1&limit=1'))
print('term 2               :', count('/rest/v1/questions?select=id&term=eq.2&limit=1'))
print('written (term 1)     :', count('/rest/v1/questions?select=id&kind=eq.written&term=eq.1&limit=1'))
print('in pack', pack['version'], '        :', count('/rest/v1/questions?select=id&pack_id=eq.' + pack4 + '&limit=1'))
st, rows = call('GET', '/rest/v1/content_packs?select=version,is_active,label&order=version')
print('packs:', rows)
st, pv = call('POST', '/rest/v1/rpc/pack_version', {})
print('pack_version:', pv)