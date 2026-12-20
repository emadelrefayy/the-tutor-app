# Rebuilds the pack the app ships with from the live pack on the server.
#
#   python3 tool/fetch_pack_asset.py --write
#
# The app reads content through a function on the server, so the bundled file is
# only the offline seed. It still has to hold what the server holds, or a phone
# that installs and opens without a network shows a different game.

import glob
import json
import sys
import urllib.error
import urllib.request
from _key import service_key

BASE = 'https://igsypezujfzumipfncmy.supabase.co'
ASSET = '/downloads/exam_night/assets/content/content_pack.json'
KEYS = ('id', 'subject_id', 'grade', 'term', 'unit', 'lesson', 'kind',
        'accepted_answers', 'difficulty', 'prompt', 'options', 'correct_index',
        'explanation', 'image_path')


def headers():
    key = service_key()
    return {'apikey': key, 'Authorization': 'Bearer ' + key, 'Accept-Profile': 'v2'}


def get(h, path):
    req = urllib.request.Request(BASE + path, headers=dict(h))
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read())


def main():
    h = headers()
    pack = get(h, '/rest/v1/content_packs?select=id,version,label,schema_version,published_at&is_active=eq.true')[0]
    print('live pack:', pack['version'], pack['label'])

    rows = []
    offset = 0
    while True:
        page = get(h, f'/rest/v1/questions?select=' + ','.join(KEYS) +
                   f'&pack_id=eq.{pack["id"]}&order=id&offset={offset}&limit=1000')
        if not page:
            break
        rows.extend(page)
        offset += len(page)
        if offset % 5000 == 0:
            print('  fetched', offset)
    print('questions on the server:', len(rows))

    existing = json.load(open(ASSET))
    questions = []
    for row in rows:
        q = {k: row.get(k) for k in KEYS}
        q['accepted_answers'] = q.get('accepted_answers') or []
        q['options'] = q.get('options') or []
        questions.append(q)

    out = {
        'version': pack['version'],
        'label': pack['label'],
        'schema_version': pack['schema_version'],
        'published_at': pack['published_at'],
        'subjects': existing['subjects'],
        'questions': questions,
        'characters': existing['characters'],
    }
    print('questions:', len(questions),
          'term 1:', sum(1 for q in questions if q['term'] == 1),
          'term 2:', sum(1 for q in questions if q['term'] == 2),
          'written:', sum(1 for q in questions if q['kind'] == 'written'))

    if '--write' not in sys.argv:
        print('dry run: nothing written')
        return
    open(ASSET, 'w').write(json.dumps(out, ensure_ascii=False, indent=2) + '\n')
    print('wrote', ASSET)


if __name__ == '__main__':
    main()