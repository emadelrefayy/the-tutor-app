# Loads one grade's term-two banks into the active pack, after lining each item
# up with the term-two book index.
#
#   python3 tool/load_term2_banks.py --grade 6 --dry
#   python3 tool/load_term2_banks.py --grade 6 --write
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
def _grade():
    for i, a in enumerate(sys.argv):
        if a == '--grade':
            return int(sys.argv[i + 1])
        if a.startswith('--grade='):
            return int(a.split('=', 1)[1])
    return 4


GRADE = _grade()
BANKS = sorted(glob.glob(f'/downloads/g{GRADE}_*_term2-*.json'))
INDEX = '/downloads/term2_index'

# Some banks name the subject after the book's language (math_ar). The app and
# the server keep one id per subject, so the alias maps it back.
SUBJECT_ALIAS = {'math_ar': 'math', 'math_en': 'math',
                 'islamic': 'islamic_religion', 'islamic_education': 'islamic_religion'}

# The Arabic index files came out of the contents pages with the letters mangled
# ("الوحدة األولى", "بالدي" instead of "بلادي"). For those subjects the bank's own
# wording is cleaner and also comes from the book, so --keep-bank-text keeps it
# and the index is used only to check the item really sits in the book.
KEEP_BANK_TEXT = '--keep-bank-text' in sys.argv


def held_ids():
    """Ids the parent asked to hold back, one per line in a file."""
    for i, a in enumerate(sys.argv):
        if a == '--skip-ids':
            path = sys.argv[i + 1]
        elif a.startswith('--skip-ids='):
            path = a.split('=', 1)[1]
        else:
            continue
        return {line.strip() for line in open(path) if line.strip()}
    return set()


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


DIFFICULTY = {'easy': 1, 'medium': 2, 'hard': 3, '1': 1, '2': 2, '3': 3}


def fallback_difficulty():
    """A difficulty to use for a value I do not know, when the parent says so."""
    for i, a in enumerate(sys.argv):
        if a == '--unknown-difficulty':
            return int(sys.argv[i + 1])
        if a.startswith('--unknown-difficulty='):
            return int(a.split('=', 1)[1])
    return None


FALLBACK = None


def difficulty_of(item):
    """1, 2 or 3. A value I do not know returns None and the item is reported,
    not guessed into a difficulty the book never gave it."""
    value = item.get('difficulty')
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        return value if 1 <= value <= 3 else None
    return DIFFICULTY.get(str(value).strip().lower())


def build():
    global FALLBACK
    FALLBACK = fallback_difficulty()
    books = load_indexes(INDEX)
    rows = []
    stats = {}
    skipped = []
    held = []
    HOLD = held_ids()
    for path in BANKS:
        bank = json.load(open(path))
        meta = bank.get('meta') or {}
        for item in bank.get('items') or []:
            subject = SUBJECT_ALIAS.get(str(item.get('subject')), str(item.get('subject')))
            grade = item.get('grade')
            if item.get('id') in HOLD:
                held.append(item.get('id'))
                continue
            entries = []
            for lang, book_entries in books.get((grade, subject), []):
                entries += book_entries
            entry, how = (None, 'no index for this subject')
            if entries:
                entry, how = place(item.get('lesson') or item.get('unit') or '', entries)

            if KEEP_BANK_TEXT:
                unit = item.get('unit') or ''
                lesson = item.get('lesson') or ''
            else:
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

            difficulty = difficulty_of(item)
            if difficulty is None:
                if FALLBACK is None:
                    skipped.append((item.get('id'), item.get('difficulty')))
                    continue
                # The parent's decision: a missing difficulty is the neutral
                # middle, so it neither inflates nor deflates the points.
                difficulty = FALLBACK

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
                'difficulty': difficulty,
                'prompt': (item.get('question') or '').strip(),
                'options': options,
                'correct_index': correct,
                'explanation': (item.get('explanation') or '').strip(),
                'image_path': None,
            })
    return rows, stats, skipped, held


def main():
    rows, stats, skipped, held = build()
    print(f'grade {GRADE} banks: {len(BANKS)}')
    print('items read:', len(rows))
    print(f'{"subject":<18} {"total":>6} {"on index":>9} {"bank only":>10} {"with unit":>10} {"written":>8}')
    for subject in sorted(stats):
        s = stats[subject]
        print(f'{subject:<18} {s["total"]:>6} {s["index"]:>9} {s["bank"]:>10} '
              f'{s["unit"]:>10} {s["written"]:>8}')
    if skipped:
        print(f'NOT loaded, difficulty I do not know: {len(skipped)}')
        for qid, value in skipped:
            print(f'  {qid}: difficulty {value!r}')
    if held:
        print(f'HELD BACK on request: {len(held)}')
        for qid in held:
            print(f'  {qid}')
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
    print(f'  grade {GRADE} term 2      :', count(f'term=eq.2&grade=eq.{GRADE}'))
    print(f'  written grade {GRADE} t2  :', count(f'term=eq.2&grade=eq.{GRADE}&kind=eq.written'))
    for subject in sorted(stats):
        base = f'term=eq.2&grade=eq.{GRADE}&subject_id=eq.{subject}'
        print(f'  g{GRADE} t2 {subject:<18}: {count(base)} '
              f'(unit: {count(base + "&unit=neq.")})')
    status, pv = call(headers, 'POST', '/rest/v1/rpc/pack_version', {})
    print('pack_version:', pv)


if __name__ == '__main__':
    main()