# فحص ملف SQL قبل ما يتبعت لحد.
#
#   python3 tool/check_sql_file.py tool/sql/*.sql /downloads/ar_balance_*.txt
#
# القاعدة اللي بيمسكها: أي نص عربي بره تعليق وبره علامات تنصيص هو شرح مكتوب
# بالسليقة، والـSQL editor بيقراه كود ويرمي syntax error — وده اللي حصل فعلاً
# مع أول سطر في ملف الأرصدة. العربي المسموح هو اللي جوّه "..." أو '...'
# (أسماء الأعمدة بالعربي في النتيجة)، والتعليقات اللي بتبدأ بـ-- أو /* */.
#
# الفحص ده مش بديل عن التشغيل: الملفات بتتشغّل فعلاً على نسخة Postgres محلية
# بنفس الـmigrations قبل ما تتبعت.

import re
import sys

ARABIC = re.compile(r'[\u0600-\u06FF]')
QUOTED = re.compile(r'"(?:[^"]|"")*"|\'(?:[^\']|\'\')*\'')
# نصوص $q$...$q$ اللي في ملفات التحميل: عربي جوه نص، مش شرح.
DOLLAR = re.compile(r'\$[A-Za-z_]*\$.*?\$[A-Za-z_]*\$')


def check(path):
    problems = []
    in_block_comment = False
    with open(path, encoding='utf-8') as handle:
        for number, raw in enumerate(handle, 1):
            line = raw.rstrip('\n')
            stripped = line.strip()
            if in_block_comment:
                if '*/' in stripped:
                    in_block_comment = False
                continue
            if not stripped or stripped.startswith('--'):
                continue
            if stripped.startswith('/*'):
                if '*/' not in stripped:
                    in_block_comment = True
                continue
            # بعد شيل النصوص المنصّصة، بنشيل أي تعليق في آخر السطر كمان:
            # v := replace(...);   -- شرح  ← ده SQL سليم.
            code = QUOTED.sub('', DOLLAR.sub('', stripped))
            code = re.sub(r'--.*$', '', code)
            if ARABIC.search(code):
                problems.append((number, stripped[:90]))
    return problems


def main():
    paths = sys.argv[1:]
    if not paths:
        print('usage: python3 tool/check_sql_file.py FILE...')
        return 2
    failed = False
    for path in paths:
        problems = check(path)
        if problems:
            failed = True
            print('مش سليم:', path)
            for number, text in problems[:20]:
                print('  سطر %d: %s' % (number, text))
        else:
            print('سليم:', path)
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
