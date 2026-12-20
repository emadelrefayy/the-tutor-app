# Renumbers a grade's maths units to a sequence starting at one, keeping the
# chapter title the book prints after the number.
#
#   python3 tool/renumber_math_units.py --grade 2 --from 7 --dry
#   python3 tool/renumber_math_units.py --grade 2 --from 7 --write
#
# "الفصل السابع: النقود" becomes "الفصل الأول: النقود", "Chapter 7: Money"
# becomes "Chapter 1: Money", and "المحور الثالث - الوحدة التاسعة: الكسور"
# becomes "المحور الثالث - الوحدة الأولى: الكسور" when --from is 9. A unit name
# with no chapter number in it is left alone and listed.
#
# The number is written as an Arabic word for الفصل and الوحدة, and as digits for
# Chapter, so the same book reads the same way everywhere.

import collections
import glob
import json
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from _key import service_key

BASE = 'https://igsypezujfzumipfncmy.supabase.co'

MASCULINE = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس',
             'السابع', 'الثامن', 'التاسع', 'العاشر', 'الحادي عشر',
             'الثاني عشر', 'الثالث عشر']
FEMININE = ['الأولى', 'الثانية', 'الثالثة', 'الرابعة', 'الخامسة', 'السادسة',
            'السابعة', 'الثامنة', 'التاسعة', 'العاشرة', 'الحادية عشرة',
            'الثانية عشرة', 'الثالثة عشرة']

# every spelling of a number, mapped to the number itself
NUMBERS = {}
for i, word in enumerate(MASCULINE, start=1):
    NUMBERS[word] = i
for i, word in enumerate(FEMININE, start=1):
    NUMBERS[word] = i
    NUMBERS['ال' + word] = i


def option(name, default=None):
    for i, a in enumerate(sys.argv):
        if a == name:
            return sys.argv[i + 1]
        if a.startswith(name + '='):
            return a.split('=', 1)[1]
    return default


GRADE = int(option('--grade', '3'))
FIRST = int(option('--from', '7'))
UNIT = re.compile(
    r'^\s*(?:(?P<axis>المحور\s+[^-]+?)\s*-\s*)?'
    r'(?P<kind>الفصل|الوحدة|Chapter|Unit)\s+'
    r'(?P<number>[^\s:]+(?:\s+[^\s:]+)?)\s*'
    r'(?::\s*(?P<title>.*))?$'
)


def number_of(text):
    """The chapter number written in a unit name, or None."""
    text = (text or '').strip()
    if re.fullmatch(r'\d+', text):
        return int(text)
    return NUMBERS.get(text)


def renamed(unit):
    m = UNIT.match(unit or '')
    if not m:
        return None
    axis, kind, number, title = m.group('axis'), m.group('kind'), m.group('number'), m.group('title')
    n = number_of(number)
    if n is None or n < FIRST:
        return None
    new = n - FIRST + 1
    if new < 1 or new > len(MASCULINE):
        return None
    if kind == 'الوحدة':
        word = FEMININE[new - 1]      # الوحدة is feminine
    elif kind == 'الفصل':
        word = MASCULINE[new - 1]
    else:
        word = str(new)
    out = f'{axis.strip()} - ' if axis else ''
    out += f'{kind} {word}'
    if title:
        out += f': {title}'
    return out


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
    headers = auth()
    status, packs = call(headers, 'GET', '/rest/v1/content_packs?select=id,version,is_active&is_active=eq.true')
    active = packs[0]
    pack = active['id']
    filt = f'pack_id=eq.{pack}&grade=eq.{GRADE}&term=eq.2&subject_id=eq.math'

    rows = []
    off = 0
    while True:
        status, page = call(headers, 'GET',
                            f'/rest/v1/questions?select=id,unit&{filt}&order=id&limit=1000&offset={off}')
        if status >= 300:
            print('FAILED reading', status, page)
            return
        rows += page
        off += 1000
        if len(page) < 1000:
            break

    plan = collections.Counter()
    for r in rows:
        new = renamed(r['unit'])
        if new and new != r['unit']:
            plan[(r['unit'], new)] += 1
    print(f'grade {GRADE} maths rows:', len(rows))
    print('units to rename:')
    for (old, new), n in sorted(plan.items()):
        print(f'   {n:>4}  {old!r} -> {new!r}')
    untouched = collections.Counter(r['unit'] for r in rows if r['unit'] not in {o for o, _ in plan})
    print('units left as they are:', dict(untouched))
    if '--write' not in sys.argv:
        print('dry run: nothing written')
        return

    for (old, new), n in plan.items():
        path = '/rest/v1/questions?' + filt + '&unit=eq.' + urllib.parse.quote(old)
        status, body = call(headers, 'PATCH', path, {'unit': new}, prefer='return=minimal')
        print('  renamed', n, '->', status, body if status >= 300 else '')

    new_version = active['version'] + 1
    status, body = call(headers, 'PATCH', f'/rest/v1/content_packs?version=eq.{active["version"]}',
                        {'version': new_version,
                         'label': 'بنك الأسئلة — الترم الأول والثاني (صفوف 1-6)',
                         'published_at': '2026-12-20T00:00:00Z'},
                        prefer='return=minimal')
    print('pack version bumped to', new_version, '->', status)

    rows = []
    off = 0
    while True:
        status, page = call(headers, 'GET',
                            f'/rest/v1/questions?select=unit&{filt}&order=id&limit=1000&offset={off}')
        rows += page
        off += 1000
        if len(page) < 1000:
            break
    print('units now:', json.dumps(dict(collections.Counter(r['unit'] for r in rows)),
                                  ensure_ascii=False))
    status, pv = call(headers, 'POST', '/rest/v1/rpc/pack_version', {})
    print('pack_version:', pv)


if __name__ == '__main__':
    main()