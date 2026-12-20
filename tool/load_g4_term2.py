# Loads the seven grade-four term-two banks into the active pack, after lining
# each item up with the term-two book index.
#
#   python3 tool/load_g4_term2.py --dry
#   python3 tool/load_g4_term2.py --write
#
# The banks already name a unit and a lesson. The index is used to confirm them
# and to take the book's own wording where it matches; where the index has
# nothing close, the bank's own wording stays, because it came from the book and
# is not a guess. Nothing is invented.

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
BANKS = sorted(glob.glob('/downloads/g4_*_term2-*.json'))
INDEX = '/downloads/term2_index'


def auth():
    key = service_key()
    return {'apikey': key, 'Authorization': 'Bearer ' + key, 'Accept-Profile': 'v2',
            'Content-Profile': 'v2', 'Content-Type': 'application/json'}


def call(headers, method, path, body=None, prefer=None, raw=False):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=dict(headers))
    if prefer:
        req.add_header('Prefer', prefer)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            payload = r.read()
            return r.status, (payload if raw else json.loads(payload or b'null'))
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def build():
    books = load_indexes(INDEX)
    rows = []
    stats = {}
    for path in BANKS:
        bank = json.load(open(path))
        meta = bank.get('meta') or {}
        for item in bank.get('items') or []:
            subject = str(item.get('subject'))
            grade = item.get('grade')
            entries = []
            for lang, book_entries in books.get((grade, subject), []):
                entries += book_entries
            entry, how = (None, 'no index for this subject')
            if entries:
                entry, how = place(item.get('lesson') or item.get('unit') or '', entries)

            unit = entry['unit'] if entry and entry['unit'] else (item.get('unit') or '')
            lesson = entry['lesson'] if entry and entry['lesson'] else (item.get('lesson') or '')
            st = stats.setdefault(subject, {'total': 0, 'index': 0, 'bank': 0,
                                            'written': 0, 'unit': 0})
            st['total'] += 1
            if entry:
                st['index'] += 1
            else:
                st['bank'] += 1
            if unit:
                st['unit'] += 1

            kind = 'written' if item.get('type') == 'written' else 'choice'
            if kind == 'written':
                st['written'] += 1
                accepted = [item.get('answer') or ''] + list(item.get('accepted') or [])
                accepted = [a for a in dict.fromkeys(x.strip() for x in accepted) if a]
                options, correct = [], 0
            else:
                options = [str(c) for c in (item.get('choices') or [])]
                correct = int(item.get('correct_index') or 0)
                accepted = []

            rows.append({
                'id': item['id'],
                'subject_id': subject,
                'grade': grade,
                'term': 2,
                'unit': unit,
                'lesson': lesson,
                'kind': kind,
                'accepted_answers': accepted,
                'difficulty': int(item.get('difficulty') or 1),
                'prompt': (item.get('question') or '').strip(),
                'options': options,
                'correct_index': correct,
                'explanation': (item.get('explanation') or '').strip(),
                'image_path': None,
            })
    return rows, stats


def main():
    rows, stats = build()
    print('items read:', len(rows))
    print(f'{"subject":<18} {"total":>6} {"on index":>9} {"bank only":>10} {"with unit":>10} {"written":>8}')
    for subject in sorted(stats):
        s = stats[subject]
        print(f'{subject:<18} {s["total"]:>6} {s["index"]:>9} {s["bank"]:>10} '
              f'{s["unit"]:>10} {s["written"]:>8}')
    print(f'{"TOTAL":<18} {len(rows):>6} '
          f'{sum(s["index"] for s in stats.values()):>9} '
          f'{sum(s["bank"] for s in stats.values()):>10} '
          f'{sum(s["unit"] for s in stats.values()):>10} '
          f'{sum(s["written"] for s in stats.values()):>8}')

    if '--write' not in sys.argv:
        print()
        print('dry run: nothing written')
        return

    headers = auth()
    status, packs = call(headers, 'GET', '/rest/v1/content_packs?select=id,version,is_active&is_active=eq.true')
    active = packs[0]
    print()
    print('active pack before:', active)

    sent = 0
    for i in range(0, len(rows), 200):
        chunk = [{**row, 'pack_id': active['id']} for row in rows[i:i + 200]]
        status, body = call(headers, 'POST', '/rest/v1/questions?on_conflict=id', chunk,
                            prefer='resolution=merge-duplicates,return=minimal')
        if status >= 300:
            print('FAILED', status, body)
            return
        sent += len(chunk)
        print('  sent', sent)

    new_version = active['version'] + 1
    status, body = call(headers, 'PATCH', f'/rest/v1/content_packs?version=eq.{active["version"]}',
                        {'version': new_version,
                         'label': 'بنك الأسئلة — الترم الأول والثاني (صفوف 1-6)',
                         'published_at': '2026-12-20T00:00:00Z'},
                        prefer='return=minimal')
    print('pack version bumped to', new_version, '->', status)

    def count(query):
        req = urllib.request.Request(BASE + '/rest/v1/questions?select=id&' + query + '&limit=1',
                                     headers=dict(headers, **{'Prefer': 'count=exact'}))
        with urllib.request.urlopen(req, timeout=60) as r:
            cr = r.headers.get('Content-Range', '')
            return int(cr.split('/')[-1]) if '/' in cr else -1

    print()
    print('read back from the server:')
    print('  all questions        :', count(''))
    print('  term 1               :', count('term=eq.1'))
    print('  term 2               :', count('term=eq.2'))
    print('  grade 4 term 2       :', count('term=eq.2&grade=eq.4'))
    print('  written grade 4 t2   :', count('term=eq.2&grade=eq.4&kind=eq.written'))
    for subject in sorted(stats):
        print(f'  g4 t2 {subject:<18}: {count("term=eq.2&grade=eq.4&subject_id=eq." + subject)} '
              f'(unit: {count("term=eq.2&grade=eq.4&subject_id=eq." + subject + "&unit=neq.")})')
    status, pv = call(headers, 'POST', '/rest/v1/rpc/pack_version', {})
    print('pack_version:', pv)


if __name__ == '__main__':
    main()