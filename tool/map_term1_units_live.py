# Fills the unit of the term-one questions that have a lesson but no unit.
#
#   python3 tool/map_term1_units_live.py --dry
#   python3 tool/map_term1_units_live.py --write
#
# Two passes, both grounded in the book index at /downloads/term1_index:
#
#   1. Books that have units. The lesson is matched to the unit that contains it
#      with the same rules used for the first term-one pass (tool/map_units.py):
#      the same title, one title inside the other, or nearly all the same words.
#   2. Books whose contents page lists chapters only, with no unit level (the
#      grade one and two maths books and the English maths books). There the
#      chapter is the grouping the book itself gives, so the chapter title
#      becomes the unit. The chapter is found by its printed title, or by the
#      chapter number printed in the lesson name ("Lesson 1-5", "الدرس ١-٥",
#      "Chapter 3"), which is the numbering the book itself uses.
#
# Anything the index cannot place stays without a unit and is reported. A wrong
# unit is worse than an empty one.

import collections
import glob
import json
import pathlib
import re
import sys
import urllib.error
import urllib.request

sys.path.insert(0, '/downloads/exam_night/tool')
from map_units import SUBJECT_KEYS, load_books, norm, place, tokens
from _key import service_key

BASE = 'https://igsypezujfzumipfncmy.supabase.co'
ARCHIVE = pathlib.Path('/downloads/term1_index')

ARABIC_NUMBERS = {
    'الأول': 1, 'الاول': 1, 'الثاني': 2, 'الثالث': 3, 'الرابع': 4, 'الخامس': 5,
    'السادس': 6, 'السابع': 7, 'الثامن': 8, 'التاسع': 9, 'العاشر': 10,
    'الحادي عشر': 11, 'الثاني عشر': 12,
}


def chapter_number(label):
    """The number a chapter prints for itself: Chapter 3, الفصل الثالث."""
    text = str(label or '')
    digits = re.search(r'(\d+)', text)
    if digits:
        return int(digits.group(1))
    for word, number in ARABIC_NUMBERS.items():
        if word in text:
            return number
    return None


def load_chapter_books():
    """Books whose grouping is chapters, keyed like load_books.

    Two shapes count: a contents page that lists chapters only, and a contents
    page whose "units" carry no lesson titles and are themselves chapters
    ("الفصل الأول: الطبيعة من حولنا"). English books list units with no lesson
    titles too, and they are left out on purpose: there "Lesson 3" is the third
    lesson inside a unit, so reading 3 as the unit number would be wrong.
    """
    out = {}
    for f in sorted(ARCHIVE.glob('books/*.json')):
        d = json.load(open(f))
        b = d.get('book') or {}
        chapters = []
        if not d.get('units') and d.get('chapters'):
            for c in d['chapters']:
                title = (c.get('title') or '').strip()
                label = (c.get('chapter') or '').strip()
                if not title:
                    continue
                chapters.append({
                    'unit': f'{label}: {title}' if label else title,
                    'title': title,
                    'num': chapter_number(label),
                    'n_title': norm(title),
                    'tokens': tokens(norm(title)),
                })
        elif d.get('units'):
            empty_lessons = all(not (u.get('lessons') or u.get('items'))
                                for u in d['units'])
            chapter_units = all(str(u.get('unit') or '').startswith(('الفصل', 'Chapter'))
                                for u in d['units'])
            if empty_lessons and chapter_units:
                for u in d['units']:
                    title = (u.get('unit_title') or '').strip()
                    label = (u.get('unit') or '').strip()
                    if not title:
                        continue
                    chapters.append({
                        'unit': f'{label}: {title}' if label else title,
                        'title': title,
                        'num': chapter_number(label),
                        'n_title': norm(title),
                        'tokens': tokens(norm(title)),
                    })
        if chapters:
            out.setdefault((b.get('grade'), b.get('subject_key')), []).extend(chapters)
    return out


LESSON_NUMBER = re.compile(r'(?:lesson|chapter|الدرس|الفصل)?\s*(\d+)\s*[-–.]\s*\d+')
CHAPTER_ONLY = re.compile(r'(?:chapter|الفصل)\s*(\d+)')


def place_chapter(lesson, chapters):
    """Returns (chapter, how) or (None, reason)."""
    raw = str(lesson or '')
    core = norm(raw)
    if not core:
        return None, 'empty lesson name'
    for c in chapters:
        if core == c['n_title']:
            return c, 'the chapter title'
    best = None
    for c in chapters:
        target = c['n_title']
        if len(target) >= 5 and (target in core or (len(core) >= 5 and core in target)):
            if best is None or len(target) > len(best[0]['n_title']):
                best = (c, 'one title inside the other')
    if best:
        return best
    q_tokens = tokens(core)
    if len(q_tokens) >= 2:
        ratio, entry = 0.0, None
        for c in chapters:
            if not c['tokens']:
                continue
            shared = len(q_tokens & c['tokens'])
            r = shared / max(len(q_tokens), len(c['tokens']))
            if r > ratio:
                ratio, entry = r, c
        if entry is not None and ratio >= 0.8:
            return entry, 'nearly all the same words'
    number = LESSON_NUMBER.search(core)
    if number:
        wanted = int(number.group(1))
        for c in chapters:
            if c['num'] == wanted:
                return c, 'the chapter number in the lesson name'
    only = CHAPTER_ONLY.search(core)
    if only:
        wanted = int(only.group(1))
        for c in chapters:
            if c['num'] == wanted:
                return c, 'the chapter number in the lesson name'
    return None, 'no chapter close enough'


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


def read_term_one(headers, pack):
    rows = []
    off = 0
    while True:
        status, page = call(headers, 'GET',
                            f'/rest/v1/questions?select=id,grade,subject_id,lesson,unit'
                            f'&pack_id=eq.{pack}&term=eq.1&order=id&limit=1000&offset={off}')
        if status >= 300:
            raise SystemExit(f'FAILED reading {status} {page}')
        rows += page
        off += 1000
        if len(page) < 1000:
            return rows


def main():
    headers = auth()
    status, packs = call(headers, 'GET', '/rest/v1/content_packs?select=id,version,is_active&is_active=eq.true')
    active = packs[0]
    pack = active['id']

    rows = read_term_one(headers, pack)
    empty = [r for r in rows if not (r['unit'] or '').strip()]
    print('term one questions:', len(rows))
    print('without a unit before:', len(empty))

    books = load_books()
    chapter_books = load_chapter_books()
    print('books with units:', len(books), '| chapter-only books:', len(chapter_books))

    placed = collections.defaultdict(list)
    how_count = collections.Counter()
    leftover = collections.Counter()
    for r in empty:
        keys = SUBJECT_KEYS.get(r['subject_id'], [r['subject_id']])
        lesson = r['lesson'] or ''

        entries = []
        for k in keys:
            entries += books.get((r['grade'], k), [])
        entry, how = place(lesson, entries)
        if entry and (entry.get('unit') or '').strip():
            placed[entry['unit'].strip()].append(r['id'])
            how_count['unit: ' + how] += 1
            continue

        chapters = []
        for k in keys:
            chapters += chapter_books.get((r['grade'], k), [])
        chapter, how2 = place_chapter(lesson, chapters)
        if chapter:
            placed[chapter['unit']].append(r['id'])
            how_count['chapter: ' + how2] += 1
            continue

        leftover[(r['grade'], r['subject_id'], how2)] += 1

    total = sum(len(v) for v in placed.values())
    print('can be placed on a unit:', total)
    print('stay without a unit:', len(empty) - total)
    print()
    print('how they matched:')
    for how, n in how_count.most_common():
        print(f'   {n:>5}  {how}')
    print()
    print('left without a unit, by grade and subject:')
    by_gs = collections.Counter()
    for (grade, subject, _), n in leftover.items():
        by_gs[(grade, subject)] += n
    for (grade, subject), n in sorted(by_gs.items()):
        print(f'   {n:>5}  grade {grade} {subject}')
    print()
    print('units that will receive questions:', len(placed))
    sample = sorted(placed.items(), key=lambda kv: -len(kv[1]))[:10]
    for unit, ids in sample:
        print(f'   {len(ids):>4}  {unit}')

    if '--write' not in sys.argv:
        print('dry run: nothing written')
        return

    sent = 0
    for unit, ids in placed.items():
        for i in range(0, len(ids), 100):
            chunk = ids[i:i + 100]
            path = '/rest/v1/questions?id=in.(' + ','.join(chunk) + ')'
            status, body = call(headers, 'PATCH', path, {'unit': unit}, prefer='return=minimal')
            if status >= 300:
                print('FAILED', unit, status, body)
                return
            sent += len(chunk)
    print('questions updated:', sent)

    new_version = active['version'] + 1
    status, body = call(headers, 'PATCH', f'/rest/v1/content_packs?version=eq.{active["version"]}',
                        {'version': new_version,
                         'label': 'بنك الأسئلة — الترم الأول والثاني (صفوف 1-6)',
                         'published_at': '2026-12-20T00:00:00Z'},
                        prefer='return=minimal')
    print('pack version bumped to', new_version, '->', status)

    rows = read_term_one(headers, pack)
    after = sum(1 for r in rows if not (r['unit'] or '').strip())
    print('after: term one without a unit:', after, 'of', len(rows))
    status, pv = call(headers, 'POST', '/rest/v1/rpc/pack_version', {})
    print('pack_version:', pv)


if __name__ == '__main__':
    main()