# Places every term-one question on the book index that the archive describes.
#
#   python3 tool/map_units.py            # report only
#   python3 tool/map_units.py --write    # also write /tmp/unit_mapping.json
#
# The bank names a lesson the way the live game named it ("الدرس الأول: الأماكن
# والاتجاهات من حولنا - الفترة الأولى: ..."), and the book index names the same
# thing its own way. So both sides are normalised, the numbering prefixes are
# taken off, and then a question is placed only on one of three defensible
# matches: the same title, one title inside the other, or nearly all the same
# words. Anything else stays unplaced: a wrong unit is worse than an empty one.

import json
import pathlib
import re
import sys

ARCHIVE = pathlib.Path('/downloads/term1_index')
PACK = pathlib.Path('/downloads/exam_night/assets/content/content_pack.json')

SUBJECT_KEYS = {
    'arabic': ['arabic'],
    'islamic_religion': ['islamic', 'islamic_education'],
    'math': ['math_ar', 'math_en', 'math_fr'],
    'english': ['english'],
    'science': ['science_ar', 'science_en', 'science_fr'],
    'social_studies': ['social_studies', 'social'],
    'ict': ['ict'],
}

ARABIC_ORDINALS = ('الأول|الثاني|الثالث|الرابع|الخامس|السادس|السابع|الثامن|التاسع|'
                   'العاشر|الحادي عشر|الثاني عشر')
PREFIX = re.compile(
    r'^(?:الدرس|الوحدة|المحور|الفترة|التقييم|نشيد|مراجعة|تدريبات)\s*'
    r'(?:' + ARABIC_ORDINALS + r')?\s*[:：\-–]?\s*',
)
ENGLISH_PREFIX = re.compile(
    r'^(?:lesson|unit|chapter|theme|period)\s*[0-9ivx]+\s*[:：\-–.]?\s*', re.I,
)
NUMBERING = re.compile(r'^[0-9]+\s*[-–.]\s*[0-9]+\s*[:：\-–.]?\s*')


def norm(text):
    s = str(text or '')
    s = re.sub(r'[\u064B-\u0652\u0670\u0640]', '', s)
    s = s.translate(str.maketrans({'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا',
                                   'ة': 'ه', 'ى': 'ي', 'ؤ': 'و', 'ئ': 'ي', 'ء': ''}))
    s = s.translate(str.maketrans('٠١٢٣٤٥٦٧٨٩', '0123456789'))
    s = s.lower()
    s = re.sub(r'[^\w\u0600-\u06FF]+', ' ', s)
    return re.sub(r'\s+', ' ', s).strip()


def strip_prefix(text):
    out = text
    for _ in range(3):
        before = out
        out = PREFIX.sub('', out)
        out = ENGLISH_PREFIX.sub('', out)
        out = NUMBERING.sub('', out)
        out = out.strip(' :-–،,()')
        if out == before:
            break
    return out


def tokens(text):
    return {t for t in text.split() if len(t) > 1}


ARABIC_NUMBERS = {
    'الأول': 1, 'الثاني': 2, 'الثالث': 3, 'الرابع': 4, 'الخامس': 5, 'السادس': 6,
    'السابع': 7, 'الثامن': 8, 'التاسع': 9, 'العاشر': 10, 'الحادي عشر': 11,
    'الثاني عشر': 12, 'أول': 1, 'ثاني': 2, 'ثالث': 3, 'رابع': 4, 'خامس': 5,
}


def _printed_number(node):
    """The number a container prints for itself: Chapter 1, الوحدة الأولى."""
    for key in ('chapter', 'unit', 'concept', 'axis', 'theme'):
        value = node.get(key)
        if not isinstance(value, str):
            continue
        digits = re.search(r'(\d+)', value)
        if digits:
            return int(digits.group(1))
        for word, number in ARABIC_NUMBERS.items():
            if word in value:
                return number
    return None


def _collect(node, unit, out):
    """Walks one book index and yields (unit title, lesson title, page).

    The archive uses three shapes, and a book can mix them: units with items,
    units with lessons, a flat chapter list, and the math books' axes -> units
    -> concepts -> lessons. The walker keeps the nearest titled container as the
    unit and emits anything that carries a page, so a new shape does not need a
    new reader.
    """
    if isinstance(node, list):
        for child in node:
            _collect(child, unit, out)
        return
    if not isinstance(node, dict):
        return

    container_keys = ('units', 'items', 'lessons', 'concepts', 'chapters')
    has_children = any(isinstance(node.get(k), list) and node[k]
                       for k in container_keys)

    title = None
    for key in ('unit_title', 'title', 'unit', 'lesson', 'chapter', 'concept'):
        value = node.get(key)
        if isinstance(value, str) and value.strip() and not value.strip().isdigit():
            title = value.strip()
            break

    here = unit
    if has_children and title:
        here = title

    number = _printed_number(node)

    page = node.get('page')
    if title and isinstance(page, int):
        out.append({'unit': unit or '', 'lesson': title, 'page': page,
                    'level': 'item', 'num': number})
    elif title and not has_children and page is None and 'page' in node:
        # A unit the book names but gives no lesson titles or page for.
        out.append({'unit': '', 'lesson': title, 'page': None,
                    'level': 'unit-only', 'num': number})

    if has_children and title and number is not None:
        out.append({'unit': '', 'lesson': title, 'page': None,
                    'level': 'container', 'num': number})

    for key in container_keys:
        if key in node:
            _collect(node[key], here, out)


def load_books():
    books = {}
    for f in sorted(ARCHIVE.glob('books/*.json')):
        d = json.load(open(f))
        b = d.get('book') or {}
        grade, key = b.get('grade'), b.get('subject_key')
        entries = []
        for field in ('units', 'chapters', 'axes'):
            if d.get(field):
                _collect(d[field], '', entries)
        for e in entries:
            e['book'] = f.name
            e['n_lesson'] = norm(e['lesson'])
            e['n_lesson_core'] = norm(strip_prefix(e['lesson']))
            e['n_unit'] = norm(e['unit'])
            e['tokens'] = tokens(e['n_lesson_core'])
        books.setdefault((grade, key), []).extend(entries)
    return books


def place(question_lesson, entries):
    """Returns (entry, how) or (None, reason)."""
    raw = norm(question_lesson)
    core = norm(strip_prefix(str(question_lesson)))
    if not core:
        return None, 'empty lesson name'

    # 1. the same title, after both sides lose their numbering
    for e in entries:
        if core and core == e['n_lesson_core']:
            return e, 'same title'
    # 2. the same title as the book prints it
    for e in entries:
        if raw == e['n_lesson']:
            return e, 'same title as printed'

    # 3. one title inside the other, longest wins
    best = None
    for e in entries:
        target = e['n_lesson_core']
        if len(target) < 5:
            continue
        if target and (target in core or (len(core) >= 5 and core in target)):
            if best is None or len(target) > len(best[0]['n_lesson_core']):
                best = (e, 'one title inside the other')
    if best:
        return best

    # 4. a numbered lesson name ("1-1: ...", "3-2 ...") placed in the chapter
    #    with that number. The number is printed in the name, so this is a
    #    reading of the name, not a guess about its content.
    numbered = re.match(r'^\s*([0-9]+)\s*[-–.]\s*([0-9]+)', str(question_lesson))
    if numbered:
        wanted = int(numbered.group(1))
        for e in entries:
            if e.get('num') == wanted and e['n_lesson']:
                return e, 'the chapter number in the name'
    # 5. nearly all the same words
    q_tokens = tokens(core)
    if len(q_tokens) >= 2:
        best_ratio, best_entry = 0.0, None
        for e in entries:
            if not e['tokens']:
                continue
            shared = len(q_tokens & e['tokens'])
            ratio = shared / max(len(q_tokens), len(e['tokens']))
            if ratio > best_ratio:
                best_ratio, best_entry = ratio, e
        if best_entry is not None and best_ratio >= 0.8:
            return best_entry, 'nearly all the same words'
    return None, 'no title close enough'


def main():
    books = load_books()
    pack = json.load(open(PACK))
    questions = [q for q in pack['questions'] if q['term'] == 1]

    mapping = {}
    stats = {}
    reasons = {}
    how = {}
    for q in questions:
        key = (q['grade'], q['subject_id'])
        entries = []
        for book_key in SUBJECT_KEYS.get(q['subject_id'], []):
            entries += books.get((q['grade'], book_key), [])
        entry, why = place(q['lesson'], entries)
        st = stats.setdefault(key, {'total': 0, 'unit': 0, 'lesson': 0,
                                    'placed': 0, 'unplaced': 0})
        st['total'] += 1
        if entry is None:
            st['unplaced'] += 1
            reasons[why] = reasons.get(why, 0) + 1
            continue
        st['placed'] += 1
        how[why] = how.get(why, 0) + 1
        if entry['unit']:
            st['unit'] += 1
        if entry['lesson']:
            st['lesson'] += 1
        mapping[q['id']] = {
            'unit': entry['unit'],
            'lesson': entry['lesson'],
            'page': entry['page'],
            'book': entry['book'],
            'how': why,
        }

    print(f'term-one questions: {len(questions)}')
    print(f'placed: {len(mapping)}   unplaced: {len(questions) - len(mapping)}')
    print()
    print('by match kind:')
    for k, v in sorted(how.items(), key=lambda x: -x[1]):
        print(f'  {k}: {v}')
    print('why unplaced:')
    for k, v in sorted(reasons.items(), key=lambda x: -x[1]):
        print(f'  {k}: {v}')
    print()
    print('by grade (placed / with a real unit / with a lesson / unplaced):')
    grades = {}
    for (grade, subject), st in sorted(stats.items()):
        g = grades.setdefault(grade, {'total': 0, 'placed': 0, 'unit': 0,
                                      'lesson': 0, 'unplaced': 0})
        for field in g:
            g[field] += st[field]
        print(f'  grade {grade} {subject:<18} {st["placed"]:5}/{st["total"]:5} '
              f'unit {st["unit"]:5} lesson {st["lesson"]:5} '
              f'unplaced {st["unplaced"]:4}')
    print()
    print('totals per grade:')
    for grade in sorted(grades):
        g = grades[grade]
        print(f'  grade {grade}: placed {g["placed"]}/{g["total"]}, '
              f'unit {g["unit"]}, lesson {g["lesson"]}, unplaced {g["unplaced"]}')

    if '--write' in sys.argv:
        pathlib.Path('/tmp/unit_mapping.json').write_text(
            json.dumps(mapping, ensure_ascii=False))
        print()
        print('wrote /tmp/unit_mapping.json')


if __name__ == '__main__':
    main()
