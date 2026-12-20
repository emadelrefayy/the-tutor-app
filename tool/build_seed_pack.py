# Builds the small pack the app ships with, from the full pack on the server.
#
#   python3 tool/build_seed_pack.py --write
#
# The app downloads the rest on its first signed-in open, so this file only has
# to prove the game works: a few playable questions for every grade and term,
# small enough that the APK does not carry the whole bank.
#
# Its version is deliberately lower than the server's, because the app downloads
# a new pack only when the server's version is higher. A seed that claimed the
# server's version would never be replaced.

import glob
import json
import sys
import urllib.request
from _key import service_key

BASE = 'https://igsypezujfmpfncmy.supabase.co'
BASE = 'https://igsypezujfzumipfncmy.supabase.co'
ASSET = '/downloads/exam_night/assets/content/content_pack.json'
SEED_VERSION = 1
PER_SUBJECT = 3


def headers():
    key = service_key()
    return {'apikey': key, 'Authorization': 'Bearer ' + key, 'Accept-Profile': 'v2'}


def get(h, path):
    req = urllib.request.Request(BASE + path, headers=dict(h))
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read())


def main():
    h = headers()
    pack = get(h, '/rest/v1/content_packs?select=id,version,label,schema_version&is_active=eq.true')[0]
    rows = []
    offset = 0
    while True:
        page = get(h, '/rest/v1/questions?select=id,subject_id,grade,term,unit,lesson,kind,'
                     'accepted_answers,difficulty,prompt,options,correct_index,explanation,'
                     f'image_path&pack_id=eq.{pack["id"]}&order=id&offset={offset}&limit=1000')
        if not page:
            break
        rows.extend(page)
        offset += len(page)

    picked = {}
    written_seen = set()
    for row in rows:
        key = (row['grade'], row['term'], row['subject_id'])
        if row.get('kind') == 'choice':
            if len(picked.setdefault(key, [])) < PER_SUBJECT:
                picked[key].append(row)
        else:
            # One written question per group, so the seed can show both kinds.
            if key not in written_seen:
                written_seen.add(key)
                picked.setdefault(key, []).append(row)

    questions = [q for key in sorted(picked) for q in picked[key]]
    existing = json.load(open(ASSET))
    seed = {
        'version': SEED_VERSION,
        'label': 'محتوى البداية — الباقي ينزل من السيرفر أول ما تفتح اللعبة',
        'schema_version': pack['schema_version'],
        'published_at': '2026-12-20T00:00:00Z',
        'subjects': existing['subjects'],
        'questions': questions,
        'characters': existing['characters'],
    }

    print(f'live pack version {pack["version"]}, {len(rows)} questions')
    print(f'seed: {len(questions)} questions, {len(picked)} grade/term/subject groups, '
          f'version {SEED_VERSION}')
    by_grade_term = {}
    for (grade, term, subject) in picked:
        by_grade_term[(grade, term)] = by_grade_term.get((grade, term), 0) + 1
    print('subjects covered per grade/term:', dict(sorted(by_grade_term.items())))

    if '--write' not in sys.argv:
        print('dry run: nothing written')
        return
    open(ASSET, 'w').write(json.dumps(seed, ensure_ascii=False, indent=2) + '\n')
    print('wrote', ASSET)


if __name__ == '__main__':
    main()