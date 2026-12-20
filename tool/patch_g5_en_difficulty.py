# The book does not state a difficulty, so every question takes the neutral
# middle: medium. The grade-five English bank had marked all 831 items "easy",
# which would pay the lowest points for a whole subject. This sets them to
# medium, both in the bank file and on the server, and bumps the pack version.
#
#   python3 tool/patch_g5_en_difficulty.py --dry
#   python3 tool/patch_g5_en_difficulty.py --write

import glob
import json
import sys
import urllib.error
import urllib.request
from _key import service_key

BASE = 'https://igsypezujfzumipfncmy.supabase.co'
BANK = '/downloads/g5_english_term2-751a6b6c.json'
GRADE, TERM, SUBJECT = 5, 2, 'english'


def auth():
    key = service_key()
    return {'apikey': key, 'Authorization': 'Bearer ' + key, 'Accept-Profile': 'v2',
            'Content-Profile': 'v2', 'Content-Type': 'application/json'}


def call(headers, method, path, body=None, prefer=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=dict(headers))
    if prefer:
        req.add_header('Prefer', prefer)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            payload = r.read()
            return r.status, json.loads(payload or b'null')
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def count(headers, query):
    req = urllib.request.Request(BASE + '/rest/v1/questions?select=id&' + query + '&limit=1',
                                 headers=dict(headers, **{'Prefer': 'count=exact'}))
    with urllib.request.urlopen(req, timeout=60) as r:
        return int(r.headers.get('Content-Range', '/0').split('/')[-1])


def main():
    bank = json.load(open(BANK))
    items = bank['items']
    changed = [i['id'] for i in items if i.get('difficulty') != 'medium']
    print('bank items:', len(items), 'not medium:', len(changed))
    if '--write' not in sys.argv:
        print('dry run: nothing written')
        return

    for item in items:
        item['difficulty'] = 'medium'
    with open(BANK, 'w', encoding='utf-8') as f:
        json.dump(bank, f, ensure_ascii=False, indent=2)
        f.write('\n')
    print('bank file rewritten')

    headers = auth()
    status, packs = call(headers, 'GET', '/rest/v1/content_packs?select=id,version,is_active&is_active=eq.true')
    active = packs[0]
    print('active pack before:', active)

    filt = (f'pack_id=eq.{active["id"]}&grade=eq.{GRADE}&term=eq.{TERM}'
            f'&subject_id=eq.{SUBJECT}')
    status, body = call(headers, 'PATCH', '/rest/v1/questions?' + filt,
                        {'difficulty': 2}, prefer='return=minimal')
    print('server patch ->', status, body if status >= 300 else '')

    new_version = active['version'] + 1
    status, body = call(headers, 'PATCH', f'/rest/v1/content_packs?version=eq.{active["version"]}',
                        {'version': new_version,
                         'label': 'بنك الأسئلة — الترم الأول والثاني (صفوف 1-6)',
                         'published_at': '2026-12-20T00:00:00Z'},
                        prefer='return=minimal')
    print('pack version bumped to', new_version, '->', status)

    pack = f'pack_id=eq.{active["id"]}'
    print()
    print('read back from the server:')
    print('  pack total        :', count(headers, pack))
    print('  term 2            :', count(headers, pack + '&term=eq.2'))
    print('  g5 t2             :', count(headers, pack + f'&grade=eq.{GRADE}&term=eq.{TERM}'))
    print('  g5 t2 english     :', count(headers, filt))
    print('  g5 t2 en medium   :', count(headers, filt + '&difficulty=eq.2'))
    print('  g5 t2 en easy     :', count(headers, filt + '&difficulty=eq.1'))
    status, pv = call(headers, 'POST', '/rest/v1/rpc/pack_version', {})
    print('pack_version:', pv)


if __name__ == '__main__':
    main()