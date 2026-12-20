# نقل أرصدة الطلبة من اللعبة القديمة (schema game) إلى v2 — نسخة بالـAPI.
#
# ليه فيه نسختين؟ لأن الكتابة في v2 محتاجة صلاحية مش موجودة لمفتاح service_role
# لحد دلوقتي. النسخة اللي في tool/sql بتشتغل جوه قاعدة البيانات نفسها (SQL
# editor) ومش محتاجة أي صلاحية زيادة. النسخة دي بتشتغل من بره، وبتفيد في حاجتين:
#   * --inspect: تقرا شكل البروفايل القديم أول ما صلاحية القراءة من public تيجي.
#   * --plan/--write: لوservice_role بقى ليه قراءة وكتابة على v2.
#
# الاستخدام:
#   export SUPABASE_SERVICE_ROLE=...
#   python3 tool/migrate_balances.py --inspect
#   python3 tool/migrate_balances.py --plan          # مفيش كتابة
#   python3 tool/migrate_balances.py --write         # بيكتب بنفس قواعد الـSQL
#
# الرصيد مش عمود في أي جدول: اللعبة القديمة بتحفظ رصيد كل صف على الموبايل،
# والرصيد عندها هو state.score اللي بيتحمّل من المحفوظ في أول كل جولة، يعني
# تراكمي. فآخر جلسة للطالب في الصف هي رصيده فيه. الجولة اللي بتقف (ladder)
# بترجّع الرصيد لأوله، فمجموع نقاط المحاولات ممكن يطلع أكبر من الرصيد.
#
# قواعد الأمان زي ملف الـSQL بالحرف: مطابقة بالاسم+الصف، الغامض بيتساب، الرصيد
# بيتكتب بتاريخه القديم، والصف الفاضي في v2 بيتستبدل، وغير كده الأحدث يكسب.

import argparse
import collections
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

BASE = os.environ.get('SUPABASE_URL', 'https://igsypezujfzumipfncmy.supabase.co')
KEY = os.environ.get('SUPABASE_SERVICE_ROLE', '')

PAGE = 1000
# أول مفتاح موجود في البروفايل هو مصدر الرصيد. نفس ترتيب ملف الـSQL.
SINGLE_KEYS = ('balance_v1', 'balance', 'points')
SPLIT_KEY = 'balance_split_v'
CEILING = 1_000_000


def call(path, params=None, method='GET', body=None, schema='public'):
    url = BASE.rstrip('/') + '/rest/v1/' + path
    if params:
        url += '?' + urllib.parse.urlencode(params)
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header('apikey', KEY)
    req.add_header('Authorization', 'Bearer ' + KEY)
    req.add_header('Accept-Profile', schema)
    req.add_header('Content-Profile', schema)
    if data is not None:
        req.add_header('Content-Type', 'application/json')
    if params and params.get('on_conflict'):
        req.add_header('Prefer', 'resolution=merge-duplicates,return=representation')
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read().decode()
            return json.loads(raw) if raw.strip() else []
    except urllib.error.HTTPError as e:
        detail = e.read().decode()[:400]
        raise SystemExit(
            'السيرفر رفض الطلب (%s) على %s/%s:\n%s\n'
            'لو الرسالة permission denied، الصلاحية المطلوبة:\n'
            '  grant select on all tables in schema public to service_role;   -- للقراءة القديمة\n'
            '  grant select on v2.students to service_role;                     -- للمطابقة\n'
            '  grant select, insert, update on v2.balances to service_role;     -- للكتابة\n'
            'أو استخدم نسخة الـSQL: tool/sql/migrate_balances_01_report.sql و 02_write.sql'
            % (e.code, schema, path, detail))


def read_all(table, select='*', schema='public'):
    """بيقرا الجدول كله صفحة صفحة، عشان ما نعلّقش السيرفر."""
    out, start = [], 0
    while True:
        rows = call(table, {'select': select, 'limit': PAGE, 'offset': start}, schema=schema)
        out.extend(rows)
        if len(rows) < PAGE:
            return out
        start += PAGE


def to_int(value):
    """رقم صحيح أو None. النص الغريب بيتساب، مش بيتحوّل لصفر."""
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        return value
    if isinstance(value, float) and value.is_integer():
        return int(value)
    if isinstance(value, str):
        t = value.strip()
        if t.lstrip('-').isdigit():
            return int(t)
    return None


def old_balances(profiles):
    """(code, name, grade, balance, source) لكل صف رصيد قديم."""
    rows = []
    for p in profiles:
        prof = p.get('profile') or {}
        name = (prof.get('nickname') or prof.get('name') or '').strip()
        grade = to_int(prof.get('grade'))
        split = prof.get(SPLIT_KEY)
        if isinstance(split, dict) and split:
            for g, v in split.items():
                rows.append((p['code'], name, to_int(g), to_int(v), SPLIT_KEY))
            continue
        for k in SINGLE_KEYS:
            if k in prof:
                rows.append((p['code'], name, grade, to_int(prof[k]), k))
                break
        else:
            rows.append((p['code'], name, grade, None, None))
    return rows


def norm_name(name):
    """نفس فكرة v2.norm_name: تشكيل وهمزات ومسافات. تقريب كافي للمطابقة."""
    import re
    t = name or ''
    t = re.sub('[\u064B-\u0652\u0670\u0640]', '', t)
    t = re.sub('[أإآٱ]', 'ا', t)
    t = re.sub('[ىي]', 'ي', t)
    t = re.sub('ة', 'ه', t)
    t = re.sub(r'\s+', ' ', t)
    return t.strip()


def balances_from_game(students, sessions, attempts):
    """(device_code, name, grade, balance, last_session_at) لكل طالب في كل صف.

    الرصيد = score آخر جلسة للطالب في الصف. اللي ملهوش جلسات بيطلع برصيد None.
    """
    latest = {}
    for s in sessions:
        grade = to_int(s.get('grade'))
        if grade is None:
            continue
        at = s.get('ended_at') or s.get('received_at') or ''
        key = (s['student_id'], grade)
        if key not in latest or at > latest[key][1]:
            latest[key] = (to_int(s.get('score')), at)

    rows = []
    for st in students:
        if st.get('is_test'):
            continue
        name = (st.get('nickname') or '').strip()
        mine = {g: v for (sid, g), v in latest.items() if sid == st['id']}
        if not mine:
            rows.append((st.get('device_code'), name, to_int(st.get('grade')), None, None))
            continue
        for grade, (score, at) in sorted(mine.items()):
            rows.append((st.get('device_code'), name, grade, score, at))
    return rows


def plan(old_rows, students):
    by_name = collections.defaultdict(list)
    for s in students:
        if s.get('retired_at'):
            continue
        by_name[(norm_name(s['display_name']), s['grade'])].append(s)

    old_count = collections.Counter((norm_name(r[1]), r[2]) for r in old_rows)
    out = []
    for code, name, grade, balance, at in old_rows:
        hits = by_name.get((norm_name(name), grade), []) if name else []
        if not name:
            verdict = 'no_name'
        elif not hits:
            verdict = 'unmatched'
        elif len(hits) > 1:
            verdict = 'ambiguous'
        elif old_count[(norm_name(name), grade)] > 1:
            verdict = 'duplicate_old'
        elif balance is None:
            verdict = 'no_sessions'
        elif balance < 0:
            verdict = 'negative'
        elif balance == 0:
            verdict = 'zero'
        elif balance > CEILING:
            verdict = 'suspicious'
        else:
            verdict = 'ready'
        out.append({
            'code': code, 'name': name, 'grade': grade, 'balance': balance,
            'at': at, 'verdict': verdict,
            'student': hits[0] if len(hits) == 1 else None,
        })
    return out


def print_report(rows):
    counts = collections.Counter(r['verdict'] for r in rows)
    totals = collections.Counter()
    for r in rows:
        if r['verdict'] == 'ready':
            totals['ready'] += r['balance']
    print('%-14s %6s %10s' % ('الحالة', 'صفوف', 'مجموع'))
    for verdict in ('ready', 'already', 'zero', 'negative', 'no_sessions',
                    'unmatched', 'ambiguous', 'duplicate_old', 'no_name',
                    'suspicious'):
        if counts.get(verdict):
            print('%-14s %6d %10s' % (verdict, counts[verdict],
                                      totals.get(verdict, '')))
    skipped = [r for r in rows
               if r['verdict'] in ('unmatched', 'ambiguous', 'duplicate_old', 'no_name')]
    if skipped:
        print('\nمش هيتنقل لهم حاجة (راجعهم بعينك):')
        for r in skipped:
            print('  %-10s %-22s صف %-2s رصيد %-6s %s'
                  % (r['code'], r['name'], r['grade'], r['balance'], r['verdict']))


def _stamp(text):
    """تاريخ ISO كـdatetime، عشان المقارنة تبقى بالوقت مش بالحروف."""
    from datetime import datetime, timezone
    try:
        d = datetime.fromisoformat(str(text).replace('Z', '+00:00'))
    except ValueError:
        return datetime(1970, 1, 1, tzinfo=timezone.utc)
    return d if d.tzinfo else d.replace(tzinfo=timezone.utc)


def main():
    ap = argparse.ArgumentParser(description='نقل أرصدة الطلبة من اللعبة القديمة إلى v2')
    ap.add_argument('--inspect', action='store_true', help='يعرض شكل البروفايل القديم بس')
    ap.add_argument('--plan', action='store_true', help='تقرير كامل، مفيش كتابة')
    ap.add_argument('--write', action='store_true', help='يكتب الأرصدة في v2.balances')
    args = ap.parse_args()

    if not KEY:
        raise SystemExit('محتاج مفتاح service_role في المتغير SUPABASE_SERVICE_ROLE')
    if not (args.inspect or args.plan or args.write):
        ap.print_help()
        return

    students = read_all('students', 'id,device_code,nickname,grade,is_test,last_seen_at',
                        schema='game')
    sessions = read_all('sessions', 'student_id,grade,score,ended_at,received_at',
                        schema='game')
    attempts = read_all('attempts', 'student_id,grade,points', schema='game')
    print('طلبة اللعبة القديمة: %d (منهم %d تجريبي)'
          % (len(students), sum(1 for s in students if s.get('is_test'))))

    if args.inspect:
        print('\nجداول game: students, sessions, attempts, subjects, announcement,'
              ' att, pin_failures')
        print('الرصيد = score آخر جلسة لكل (طالب، صف).')
        print('\nعينة من الطلبة (من غير أسماء):')
        for row in students[:5]:
            print('  %s صف %-4s تجريبي=%-5s آخر ظهور %s'
                  % (row.get('device_code'), row.get('grade'),
                     row.get('is_test'), row.get('last_seen_at')))
        by_grade = collections.Counter(s.get('grade') for s in students
                                       if not s.get('is_test'))
        print('\nتوزيع الطلبة على الصفوف:', dict(sorted(
            (k, v) for k, v in by_grade.items() if k is not None)))
        return

    v2_students = read_all('students', 'id,display_name,grade,retired_at', schema='v2')
    print('طلبة v2: %d' % len(v2_students))
    rows = plan(balances_from_game(students, sessions, attempts), v2_students)
    print_report(rows)

    if not args.write:
        print('\nمفيش كتابة. شغّل --write لما الأرقام تطمّنك.')
        return

    ready = [r for r in rows if r['verdict'] == 'ready']
    if not ready:
        print('\nمفيش صفوف جاهزة للنقل.')
        return
    payload = [{
        'student_id': r['student']['id'],
        'grade': r['grade'],
        'balance': r['balance'],
        'client_updated_at': r['at'],
        'revision': 0,
    } for r in ready]

    # ملاحظة: upsert بالـREST بيستبدل الصف. عشان قاعدة "الصف الفاضي بس" و
    # "الأحدث يكسب" تتحقّق، بنقرا الصفوف الموجودة الأول ونفلتر بنفس الشرط.
    existing = {}
    for row in read_all('balances', 'student_id,grade,balance,revision,client_updated_at', schema='v2'):
        existing[(row['student_id'], row['grade'])] = row

    keep, conflicts = [], 0
    for row in payload:
        cur = existing.get((row['student_id'], row['grade']))
        if cur is None:
            keep.append(row)
            continue
        untouched = cur['balance'] == 0 and cur['revision'] == 0
        newer = (_stamp(row['client_updated_at']), row['revision']) > \
                (_stamp(cur['client_updated_at']), cur['revision'])
        if untouched or newer:
            keep.append(row)
        else:
            conflicts += 1

    if conflicts:
        print('\n%d صف سايبينه زي ما هو: التطبيق الجديد عنده رصيد أحدث.' % conflicts)
    if not keep:
        print('مفيش حاجة تتكتب.')
        return

    written = call('balances', {'on_conflict': 'student_id,grade'}, method='POST',
                   body=keep, schema='v2')
    print('\nاتكتب %d صف. مجموع الأرصدة: %d'
          % (len(written or keep), sum(r['balance'] for r in keep)))


if __name__ == '__main__':
    main()
