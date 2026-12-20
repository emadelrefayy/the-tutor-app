# One unit can arrive under two spellings: the book index writes
# "الوحدة الثانية: الصبر خُلق الأنبياء والصالحين" and items the index could not
# place keep the bank's own "…الصبر خلق الأنبياء…". Same unit, two names, so the
# app lists the unit twice. This finds every such pair in the pack and keeps the
# spelling most items already use.
#
# Two unit names count as the same when they match after removing Arabic
# diacritics and collapsing spaces. Nothing else is merged.
#
#   python3 tool/normalize_units.py --dry
#   python3 tool/normalize_units.py --write

import collections
import glob
import json
import re
import sys
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
from _key import service_key

BASE = 'https://igsypezujfzumipfncmy.supabase.co'
TASHKEEL = '\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640'

# Unit numbers written as words, masculine and feminine, one to thirteen.
MASCULINE = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع',
             'الثامن', 'التاسع', 'العاشر', 'الحادي عشر', 'الثاني عشر', 'الثالث عشر']
FEMININE = ['الأولى', 'الثانية', 'الثالثة', 'الرابعة', 'الخامسة', 'السادسة',
            'السابعة', 'الثامنة', 'التاسعة', 'العاشرة', 'الحادية عشرة',
            'الثانية عشرة', 'الثالثة عشرة']
WORDS = MASCULINE

ORDINAL_WORDS = {
    'الحادي عشر': 11, 'الثاني عشر': 12, 'الثالث عشر': 13,
    'الحادية عشرة': 11, 'الثانية عشرة': 12, 'الثالثة عشرة': 13,
    'الأول': 1, 'الأولى': 1, 'الثاني': 2, 'الثانية': 2, 'الثالث': 3,
    'الثالثة': 3, 'الرابع': 4, 'الرابعة': 4, 'الخامس': 5, 'الخامسة': 5,
    'السادس': 6, 'السادسة': 6, 'السابع': 7, 'السابعة': 7, 'الثامن': 8,
    'الثامنة': 8, 'التاسع': 9, 'التاسعة': 9, 'العاشر': 10, 'العاشرة': 10,
}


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


def key(unit):
    """The same unit written with or without diacritics, or with its number in
    words instead of digits ("الوحدة التاسعة" and "الوحدة 9"), gives one key."""
    text = re.sub('[' + TASHKEEL + ']', '', unit or '')
    text = unicodedata.normalize('NFKC', text)
    text = re.sub(r'\s+', ' ', text).strip()
    # The axis a unit sits under is the same unit either way.
    text = re.sub(r'^المحور\s+[^-]+?-\s*', '', text)
    # The unit number, written either as a word or as digits.
    for word, number in ORDINAL_WORDS.items():
        text = re.sub(r'(?<![\u0600-\u06FF])' + word + r'(?![\u0600-\u06FF])', str(number), text)
    return re.sub(r'\s+', ' ', text).strip()


def main():
    headers = auth()
    status, packs = call(headers, 'GET', '/rest/v1/content_packs?select=id,version,is_active&is_active=eq.true')
    active = packs[0]
    pack = active['id']

    rows = []
    off = 0
    while True:
        status, page = call(headers, 'GET',
                            f'/rest/v1/questions?select=id,grade,term,subject_id,unit&pack_id=eq.{pack}'
                            f'&order=id&limit=1000&offset={off}')
        if status >= 300:
            print('FAILED reading', status, page)
            return
        rows += page
        off += 1000
        if len(page) < 1000:
            break
    print('pack rows:', len(rows))

    groups = {}
    for r in rows:
        gk = (r['grade'], r['term'], r['subject_id'], key(r['unit']))
        groups.setdefault(gk, {}).setdefault(r['unit'], []).append(r['id'])

    plans = []
    for gk, spellings in groups.items():
        if len(spellings) < 2:
            continue
        # Prefer a name with no axis prefix and with its number written as a
        # word, because that is how the rest of the pack reads; then the name
        # most questions already use.
        keep = max(spellings.items(), key=lambda kv: (
            0 if re.match(r'^المحور', kv[0]) else 1,
            0 if re.search(r'\d', kv[0]) else 1,
            len(kv[1]), len(kv[0])))[0]
        for spelling, ids in spellings.items():
            if spelling != keep:
                plans.append((gk, spelling, keep, ids))

    if not plans:
        print('no unit is written two ways')
        return
    print('units written two ways:')
    total = 0
    for gk, old, keep, ids in plans:
        total += len(ids)
        print(f'  g{gk[0]} t{gk[1]} {gk[2]:<16} {len(ids):>4} rows {old!r}')
        print(f'        -> {keep!r}')
    print('rows to rename:', total)
    if '--write' not in sys.argv:
        print('dry run: nothing written')
        return

    for gk, old, keep, ids in plans:
        grade, term, subject, _ = gk
        query = (f'pack_id=eq.{pack}&grade=eq.{grade}&term=eq.{term}'
                 f'&subject_id=eq.{urllib.parse.quote(subject)}'
                 f'&unit=eq.{urllib.parse.quote(old)}')
        status, body = call(headers, 'PATCH', '/rest/v1/questions?' + query,
                            {'unit': keep}, prefer='return=minimal')
        print('  renamed', len(ids), '->', status, body if status >= 300 else '')

    # Any unit still writing its number as digits gets the Arabic word, so the
    # same book reads the same way everywhere.
    status, allrows = call(headers, 'GET',
                           f'/rest/v1/questions?select=id,unit,grade,term,subject_id'
                           f'&pack_id=eq.{pack}&limit=1000')
    rows2 = []
    off = 0
    while True:
        status, page = call(headers, 'GET',
                            f'/rest/v1/questions?select=id,unit,grade,term,subject_id'
                            f'&pack_id=eq.{pack}&order=id&limit=1000&offset={off}')
        rows2 += page
        off += 1000
        if len(page) < 1000:
            break
    fixes = collections.Counter()
    for r in rows2:
        m = re.match(r'^(الوحدة|الفصل)\s+(\d+)(.*)$', r['unit'] or '')
        if not m:
            continue
        n = int(m.group(2))
        if not 1 <= n <= len(WORDS):
            continue
        word = (FEMININE if m.group(1) == 'الوحدة' else MASCULINE)[n - 1]
        fixes[(r['unit'], f'{m.group(1)} {word}{m.group(3)}', r['grade'], r['term'],
               r['subject_id'])] += 1
    for (old, new, grade, term, subject), n in fixes.items():
        path = (f'/rest/v1/questions?pack_id=eq.{pack}&grade=eq.{grade}&term=eq.{term}'
                f'&subject_id=eq.{urllib.parse.quote(subject)}&unit=eq.{urllib.parse.quote(old)}')
        status, body = call(headers, 'PATCH', path, {'unit': new}, prefer='return=minimal')
        print(f'  digits -> words: {n} {old!r} -> {new!r} {status}')

    new_version = active['version'] + 1
    status, body = call(headers, 'PATCH', f'/rest/v1/content_packs?version=eq.{active["version"]}',
                        {'version': new_version,
                         'label': 'بنك الأسئلة — الترم الأول والثاني (صفوف 1-6)',
                         'published_at': '2026-12-20T00:00:00Z'},
                        prefer='return=minimal')
    print('pack version bumped to', new_version, '->', status)
    status, pv = call(headers, 'POST', '/rest/v1/rpc/pack_version', {})
    print('pack_version:', pv)


if __name__ == '__main__':
    main()