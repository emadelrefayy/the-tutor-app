# Grade two maths came in with two spellings of the same chapter: the index
# gives the full title ("الفصل التاسع: التقدير والجمع بإعادة التجميع") and 34 items
# the index could not place kept the bare number ("الفصل التاسع"). Same chapter,
# two names, so the app would list the chapter twice. This maps the bare name to
# the full one, taking the full names from the book index, not from typing.
#
#   python3 tool/normalize_g2_math_units.py --dry
#   python3 tool/normalize_g2_math_units.py --write

import glob
import json
import re
import sys
import urllib.error
import urllib.request
from _key import service_key

BASE = 'https://igsypezujfzumipfncmy.supabase.co'
INDEX = '/downloads/term2_index/g2_math_ar_term2.json'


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
            return r.status, json.loads(r.read() or b'null')
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def main():
    idx = json.load(open(INDEX))
    full = {}
    for unit in idx['units']:
        heading = (unit.get('heading') or '').strip()
        if heading.startswith('الفصل') and ':' in heading:
            full[heading.split(':')[0].strip()] = heading
    print('full chapter names from the index:')
    for bare, name in full.items():
        print(f'   {bare!r} -> {name!r}')

    headers = auth()
    status, packs = call(headers, 'GET', '/rest/v1/content_packs?select=id,version,is_active&is_active=eq.true')
    active = packs[0]
    pack = f'pack_id=eq.{active["id"]}&grade=eq.2&term=eq.2&subject_id=eq.math'
    status, rows = call(headers, 'GET', f'/rest/v1/questions?select=id,unit&{pack}&limit=1000')
    todo = [(r['id'], r['unit'], full[r['unit'].strip()]) for r in rows
            if r['unit'].strip() in full]
    print('rows to rename:', len(todo))
    for qid, old, new in todo[:5]:
        print(f'   {qid}: {old!r} -> {new!r}')
    if '--write' not in sys.argv:
        print('dry run: nothing written')
        return

    for qid, old, new in todo:
        status, body = call(headers, 'PATCH', f'/rest/v1/questions?id=eq.{qid}', {'unit': new},
                            prefer='return=minimal')
        if status >= 300:
            print('FAILED', qid, status, body)
            return

    new_version = active['version'] + 1
    status, body = call(headers, 'PATCH', f'/rest/v1/content_packs?version=eq.{active["version"]}',
                        {'version': new_version,
                         'label': 'بنك الأسئلة — الترم الأول والثاني (صفوف 1-6)',
                         'published_at': '2026-12-20T00:00:00Z'},
                        prefer='return=minimal')
    print('pack version bumped to', new_version, '->', status)

    status, rows = call(headers, 'GET', f'/rest/v1/questions?select=unit&{pack}&limit=1000')
    units = {}
    for r in rows:
        units[r['unit']] = units.get(r['unit'], 0) + 1
    print('g2 maths units now:', json.dumps(units, ensure_ascii=False, indent=1))
    status, pv = call(headers, 'POST', '/rest/v1/rpc/pack_version', {})
    print('pack_version:', pv)


if __name__ == '__main__':
    main()