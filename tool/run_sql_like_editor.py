# بيشغّل ملف SQL بالطريقة اللي الـSQL editor بيشتغل بيها، بأقصى تشدّد.
#
#   python3 tool/run_sql_like_editor.py FILE.sql [--dsn "host=... port=... dbname=..."]
#
# الافتراضي: كل جملة لوحدها في اتصال جديد (session جديدة) — يعني مفيش temp
# tables ولا حالة بتنتقل بين الجمل. لو الملف عدّى كده، هيعدّي في أي editor
# مهما كان بيعمل commit إمتى.
#
# ليه؟ الـeditor مش بينفّذ الملف في ترانزاكشن واحدة زي psql -f. أي حاجة معتمدة
# على جملة قبلها (زي "on commit drop" أو temp table) بتقع هناك.

import re
import subprocess
import sys


def split_statements(text):
    """يقسّم الملف لجمل بنفس طريقة الـeditor.

    الجسم بين علامتين من نوع $$ أو $tag$ فيه فواصل منقوطة كتير، والـeditor
    مبيقسّمش عليها: لازم نتتبّع العلامة المفتوحة ونقفل عند نفس العلامة.
    """
    statements, current = [], []
    in_block = False
    open_tag = None
    for line in text.splitlines():
        stripped = line.strip()
        if in_block:
            current.append(line)
            if '*/' in stripped:
                in_block = False
            continue
        if stripped.startswith('/*'):
            current.append(line)
            if '*/' not in stripped:
                in_block = True
            continue

        current.append(line)

        # A dollar-quoted body: copy the line as-is and wait for the closing tag.
        if open_tag is not None:
            if open_tag in line:
                open_tag = None
                if re.sub(r'--.*$', '', line).rstrip().endswith(';'):
                    chunk = '\n'.join(current).strip()
                    if chunk:
                        statements.append(chunk)
                    current = []
            continue

        tags = re.findall(r'(\$[A-Za-z_]*\$)', line)
        if len(tags) % 2 == 1:
            open_tag = tags[-1]
            continue

        if re.sub(r'--.*$', '', line).rstrip().endswith(';'):
            chunk = '\n'.join(current).strip()
            if chunk:
                statements.append(chunk)
            current = []
    tail = '\n'.join(current).strip()
    if tail:
        statements.append(tail)
    return statements


def main():
    if len(sys.argv) < 2:
        print('usage: python3 tool/run_sql_like_editor.py FILE.sql [--dsn DSN]')
        return 2
    path = sys.argv[1]
    dsn = 'host=127.0.0.1 port=55432 user=postgres dbname=examnight'
    if '--dsn' in sys.argv:
        dsn = sys.argv[sys.argv.index('--dsn') + 1]

    statements = split_statements(open(path, encoding='utf-8').read())
    print('جمل: %d' % len(statements))
    for index, statement in enumerate(statements, 1):
        result = subprocess.run(['psql', dsn, '-v', 'ON_ERROR_STOP=1', '-q',
                                 '-c', statement],
                                capture_output=True, text=True, timeout=60)
        if result.returncode != 0:
            print('فشلت الجملة %d (اتصال جديد):' % index)
            print('  ' + statement.strip().splitlines()[0][:120])
            print(result.stderr.strip()[-800:])
            return 1
    print('كل الـ%d جملة عدّت، كل واحدة في اتصال جديد ومن غير أي اعتماد على اللي قبلها.'
          % len(statements))
    return 0


if __name__ == '__main__':
    sys.exit(main())
