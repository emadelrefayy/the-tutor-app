# Places term-two bank items on the term-two book indexes.
#
#   python3 tool/map_units_term2.py <bank file> [more bank files] --index /downloads/term2_index
#
# The term-two indexes are one file per book, with units that hold titled items
# and a page for each: {grade, subject, language, units:[{unit_number, heading,
# items:[{title, page|pdf_page}]}]}. The bank items already carry a unit and a
# lesson written by whoever wrote the bank, so this tool's job is to line those
# up with the book: the book's unit heading and the book's item title replace
# the bank's wording where they match, and nothing is invented where they do not.

import json
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from map_units import norm, strip_prefix, tokens, place   # noqa: E402


def load_indexes(index_dir):
    books = {}
    for f in sorted(pathlib.Path(index_dir).glob('*.json')):
        d = json.load(open(f))
        grade, subject = d.get('grade'), d.get('subject')
        lang = (d.get('language') or '').lower()
        entries = []
        for u in d.get('units') or []:
            # The term-two files name a unit's heading in one of two keys, and
            # list its children under items or lessons.
            heading = (u.get('heading') or u.get('title') or '').strip()
            for it in list(u.get('items') or []) + list(u.get('lessons') or []):
                entries.append({
                    'unit': heading,
                    'lesson': (it.get('title') or '').strip(),
                    'page': it.get('page') if it.get('page') is not None else it.get('pdf_page'),
                    'book': f.name,
                    'language': lang,
                })
            if not (u.get('items') or []) and heading:
                entries.append({'unit': '', 'lesson': heading,
                                'page': u.get('page') or u.get('pdf_page'),
                                'book': f.name, 'language': lang})
        for e in entries:
            e['n_lesson'] = norm(e['lesson'])
            e['n_lesson_core'] = norm(strip_prefix(e['lesson']))
            e['n_unit'] = norm(e['unit'])
            e['tokens'] = tokens(e['n_lesson_core'])
        books.setdefault((grade, str(subject).lower()), []).append((lang, entries))
    return books


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    index_dir = '/downloads/term2_index'
    for a in sys.argv[1:]:
        if a.startswith('--index='):
            index_dir = a.split('=', 1)[1]
    books = load_indexes(index_dir)

    total = placed = with_unit = with_lesson = 0
    per_subject = {}
    for bank_path in args:
        bank = json.load(open(bank_path))
        items = bank.get('items') or []
        for item in items:
            total += 1
            grade = item.get('grade')
            subject = str(item.get('subject', '')).lower()
            entries = []
            for lang, book_entries in books.get((grade, subject), []):
                entries += book_entries
            key = (grade, subject)
            st = per_subject.setdefault(key, {'total': 0, 'placed': 0, 'unit': 0})
            st['total'] += 1
            if not entries:
                continue
            source = item.get('lesson') or item.get('unit') or ''
            entry, how = place(source, entries)
            if entry is None:
                continue
            placed += 1
            st['placed'] += 1
            if entry['unit']:
                with_unit += 1
                st['unit'] += 1
            if entry['lesson']:
                with_lesson += 1
            item['book_unit'] = entry['unit']
            item['book_lesson'] = entry['lesson']
            item['book_page'] = entry['page']
            item['book_file'] = entry['book']
            item['how'] = how

    print(f'items read: {total}')
    print(f'placed on the book index: {placed}')
    print(f'  with a real unit: {with_unit}')
    print(f'  with a lesson: {with_lesson}')
    for key in sorted(per_subject):
        st = per_subject[key]
        print(f'  grade {key[0]} {key[1]:<18} {st["placed"]:5}/{st["total"]:5} '
              f'unit {st["unit"]:5}')


if __name__ == '__main__':
    main()
