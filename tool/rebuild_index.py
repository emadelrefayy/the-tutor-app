# -*- coding: utf-8 -*-
"""
إعادة بناء bank_source_index.csv من الداتابيز نفسها.

الفكرة: الداتابيز هي المصدر. الفهرس بيتبني منها كل مرة:
  - العمود الأساسي: كل سؤال موجود في v2.questions (id, grade, term, subject, lang, unit, lesson)
  - أعمدة المصدر (source_kind, source_book, source_page) بتيجي من source_registry.csv
    لأنها مش متخزنة في الداتابيز.

الاستخدام:
    python3 rebuild_index.py          # يبني ويكتب bank_source_index.csv
    python3 rebuild_index.py --check  # يبني ويقارن بس من غير كتابة

بعد أي إضافة أو حذف أسئلة: شغّل السكربت ده، وعدّد صفوفه لازم يساوي عدد صفوف v2.questions بالحرف.
"""
import json, csv, os, sys, collections

BASE = '/workspace/ar_import'
DB_CACHE = '/workspace/analysis/questions_all.json'   # كاش من fetch_questions.py
REGISTRY = os.path.join(BASE, 'source_registry.csv')
OUT = os.path.join(BASE, 'bank_source_index.csv')

COLS = ["question_id", "grade", "term", "subject", "lang", "unit", "lesson",
        "source_kind", "source_book", "source_page"]


def load_questions():
    rows = json.load(open(DB_CACHE, encoding='utf-8'))
    return rows


def load_registry():
    reg = {}
    if not os.path.exists(REGISTRY):
        return reg
    with open(REGISTRY, encoding='utf-8') as f:
        for r in csv.DictReader(f):
            reg[r['question_id']] = (r['source_kind'], r['source_book'], r['source_page'])
    return reg


def main():
    check = '--check' in sys.argv
    qs = load_questions()
    reg = load_registry()
    out, orphans, missing = [], [], []
    for q in qs:
        qid = q['id']
        src = reg.get(qid)
        if src is None:
            missing.append(qid)
            src = ('legacy_unknown', '', '')
        out.append([qid, q.get('grade', ''), q.get('term', ''), q.get('subject_id', ''),
                    q.get('lang', ''), q.get('unit', '') or '', q.get('lesson', '') or '',
                    src[0], src[1], src[2]])
    dbids = {q['id'] for q in qs}
    orphans = [qid for qid in reg if qid not in dbids]
    out.sort(key=lambda r: r[0])
    print("questions in DB :", len(dbids))
    print("index rows      :", len(out))
    print("match           :", "YES" if len(out) == len(dbids) else "NO")
    print("registry orphans (in registry, not in DB):", len(orphans))
    print("DB rows with no registry entry:", len(missing), missing[:10])
    print("empty unit:", sum(1 for r in out if not r[5].strip()),
          "empty lesson:", sum(1 for r in out if not r[6].strip()))
    print("source_kind:", dict(collections.Counter(r[7] for r in out)))
    if check:
        return
    with open(OUT, 'w', newline='', encoding='utf-8') as f:
        w = csv.writer(f)
        w.writerow(COLS)
        w.writerows(out)
    print("written", OUT)


if __name__ == '__main__':
    main()
