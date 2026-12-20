# Re-maps one grade's term-two items onto the term-two book indexes, and updates
# only the rows that change.
#
#   python3 tool/remap_term2_grade.py --grade 1 --dry
#   python3 tool/remap_term2_grade.py --grade 1 --write
#
# An item takes the index's unit heading when the bank's own unit names the same
# unit, and the index's item title when the bank's lesson names the same item.
# Where the index has nothing for it, the bank's wording stays: it came from the
# same book and is not a guess.

import glob
import json
import sys
import urllib.error
import urllib.request

sys.path.insert(0, '/downloads/exam_night/tool')
from map_units import norm, strip_prefix, tokens, place
from map_units_term2 import load_indexes
from _key import service_key

BASE = 'https://igsypezujfzumipfncmy.supabase.co'
INDEX = '/downloads/term2_index'
def _grade():
    for i, a in enumerate(sys.argv):
        if a == '--grade':
            return int(sys.argv[i + 1])
        if a.startswith('--grade='):
            return int(a.split('=', 1)[1])
    return 4


GRADE = _grade()
BANKS = {}
for _path in sorted(glob.glob(f'/downloads/g{GRADE}_*_term2-*.json') +
                    glob.glob(f'/downloads/*_g{GRADE}_term2-*.json')):
    _meta = json.load(open(_path)).get('meta') or {}
    BANKS[_meta.get('subject')] = _path


def headers():
    key = service_key()
    return {'apikey': key, 'Authorization': 'Bearer ' + key, 'Accept-Profile': 'v2',
            'Content-Profile': 'v2', 'Content-Type': 'application/json'}


def call(h, method, path, body=None, prefer=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=dict(h))
    if prefer:
        req.add_header('Prefer', prefer)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def main():
    books = load_indexes(INDEX)
    wanted = {}
    for subject, path in BANKS.items():
        bank = json.load(open(path))
        entries = []
        for lang, book_entries in books.get((GRADE, subject), []):
            entries += book_entries
        headings = {}
        for e in entries:
            if e['unit']:
                headings.setdefault(norm(e['unit']), e['unit'])
        print(f'{subject}: {len(entries)} index entries, {len(headings)} unit headings')

        for item in bank.get('items') or []:
            lesson = item.get('lesson') or ''
            unit = item.get('unit') or ''
            entry, how = place(lesson, entries)
            if entry is None:
                heading = headings.get(norm(unit))
                if heading:
                    entry, how = {'unit': heading, 'lesson': ''}, 'the unit heading'
            if entry is None:
                how = 'left as the bank wrote it'
                new_unit, new_lesson = unit, lesson
            else:
                new_unit = entry['unit'] or unit
                new_lesson = entry['lesson'] or lesson
            wanted[item['id']] = {'unit': new_unit, 'lesson': new_lesson, 'how': how}

    how_counts = {}
    for v in wanted.values():
        how_counts[v['how']] = how_counts.get(v['how'], 0) + 1
    print('mapped:', len(wanted))
    for k, v in sorted(how_counts.items(), key=lambda x: -x[1]):
        print(f'  {k}: {v}')

    h = headers()
    current = {}
    for subject in BANKS:
        offset = 0
        while True:
            status, page = call(h, 'GET',
                                f'/rest/v1/questions?select=id,unit,lesson&term=eq.2&grade=eq.{GRADE}'
                                f'&subject_id=eq.{subject}&order=id&offset={offset}&limit=500')
            if status >= 300:
                print('read failed', status, page)
                return
            if not page:
                break
            for row in page:
                current[row['id']] = (row['unit'] or '', row['lesson'] or '')
            offset += len(page)
    print('rows on the server:', len(current))

    changes = {}
    for qid, want in wanted.items():
        if qid not in current:
            continue
        if current[qid] != (want['unit'], want['lesson']):
            changes.setdefault((want['unit'], want['lesson']), []).append(qid)
    changed_rows = sum(len(v) for v in changes.values())
    print('rows that change:', changed_rows, 'in', len(changes), 'groups')

    if '--write' not in sys.argv:
        print('dry run: nothing written')
        return

    done = 0
    for (unit, lesson), ids in changes.items():
        for i in range(0, len(ids), 100):
            chunk = ids[i:i + 100]
            status, body = call(h, 'PATCH',
                                '/rest/v1/questions?id=in.(' + ','.join(chunk) + ')',
                                {'unit': unit, 'lesson': lesson}, prefer='return=minimal')
            if status >= 300:
                print('FAILED', status, body)
                return
            done += len(chunk)
    print('updated rows:', done)

    def count(query):
        req = urllib.request.Request(BASE + '/rest/v1/questions?select=id&' + query + '&limit=1',
                                     headers=dict(h, **{'Prefer': 'count=exact'}))
        with urllib.request.urlopen(req, timeout=60) as r:
            cr = r.headers.get('Content-Range', '')
            return int(cr.split('/')[-1]) if '/' in cr else -1

    print()
    print('read back:')
    for subject in BANKS:
        base = f'term=eq.2&grade=eq.{GRADE}&subject_id=eq.{subject}'
        print(f'  {subject:<16} total {count(base)}  with unit {count(base + "&unit=neq.")}  '
              f'with lesson {count(base + "&lesson=neq.")}')
    status, pv = call(h, 'POST', '/rest/v1/rpc/pack_version', {})
    print('pack_version:', pv)


if __name__ == '__main__':
    main()