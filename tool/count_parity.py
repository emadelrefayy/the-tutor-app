"""يعدّ حالات الجرد من الصفوف نفسها، ويكتب جدول الإجمالي.

The table in docs/parity-checklist.md is generated from the rows, never typed
by hand: the rows are the truth, the totals are a count of them.
"""
import re
import sys

PATH = 'docs/parity-checklist.md'
MARKS = ['✅', '⚠️', '❌', '🆕']


def count(path=PATH):
    counts = {m: 0 for m in MARKS}
    for line in open(path, encoding='utf-8'):
        if not re.match(r'^\| \d+[^|]* \|', line):
            continue
        # الحالة ممكن تكون في أي عمود، فبندور على الخانة اللي فيها علامة.
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        for cell in cells:
            for mark in MARKS:
                if cell.startswith(mark):
                    counts[mark] += 1
                    break
            else:
                continue
            break
    return counts


if __name__ == '__main__':
    c = count(sys.argv[1] if len(sys.argv) > 1 else PATH)
    print(' / '.join(f'{c[m]} {m}' for m in MARKS), '=', sum(c.values()))
