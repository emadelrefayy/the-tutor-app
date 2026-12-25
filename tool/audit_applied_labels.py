#!/usr/bin/env python3
"""عيّنة يدوية موثّقة للتغييرات اللي اتنفّذت على v99 (توحيد التسميات).

بنسحب عيّنة عشوائية موزّعة على الصفوف والمواد، وبنحكم على كل تغيير من الكتاب نفسه:
  ١. القيمة الجديدة موجودة كعنوان حقيقي في فهرس كتاب السؤال؟
  ٢. صفحة السؤال واقعة في مدى الفصل/الوحدة بتاعة العنوان ده؟
  ٣. لو الكتاب مش مفهرس → الحالة «مش قابلة للتحقق» وبتتعدّ لوحدها.

    python3 tool/audit_applied_labels.py --n 200
"""
import argparse
import csv
import importlib.util
import json
import os
import random
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("bqc", os.path.join(HERE, "bank_quality_check.py"))
bqc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bqc)

OUT = os.path.join(os.path.dirname(HERE), "docs", "bank-quality")


def sample(rows, n, seed=20261225):
    """عيّنة طبقية: نصيب كل (صف، مادة) بحجمه."""
    rnd = random.Random(seed)
    groups = defaultdict(list)
    for r in rows:
        groups[(r.get("grade"), r.get("subject"))].append(r)
    picked = []
    total = len(rows)
    for key, items in groups.items():
        share = max(1, round(n * len(items) / total))
        picked.extend(rnd.sample(items, min(share, len(items))))
    if len(picked) > n:
        picked = rnd.sample(picked, n)
    return picked


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=200)
    ap.add_argument("--all", action="store_true", help="افحص كل التغييرات مش عيّنة")
    args = ap.parse_args()

    data = bqc.fetch_pack("/workspace/pack_v99.json")
    by = {q["id"]: q for q in data["questions"]}
    books, merged, by_file = bqc.load_index()

    applied = []
    for r in csv.DictReader(open(os.path.join(OUT, "label-map.csv"))):
        q = by.get(r["question_id"])
        if not q:
            continue
        r["grade"] = q.get("grade")
        r["subject"] = q.get("subject_id")
        applied.append(r)
    picked = applied if args.all else sample(applied, args.n)

    out = []
    verdicts = Counter()
    for r in picked:
        q = by[r["question_id"]]
        src = (q.get("source_book") or "").strip()
        book = by_file.get(src) or books.get((q.get("grade"), q.get("term"), q.get("subject_id")))
        new_n = bqc.norm(r["new_value"])
        page = q.get("source_page")
        current = (q.get("unit") if r["field"] == "unit" else q.get("lesson")) or ""
        state = {"question_id": r["question_id"], "grade": r["grade"], "subject": r["subject"],
                 "field": r["field"], "old": r["old_value"], "new": r["new_value"],
                 "page": page, "server_value": current}
        if book is None:
            state["verdict"] = "unverifiable_no_index"
        elif not bqc.in_index(new_n, book["titles"]):
            state["verdict"] = "wrong_new_not_in_book"
        elif page:
            span = None
            for names, start, end in book.get("spans", []):
                if start is not None and end is not None and start <= page < end:
                    span = (names, start, end)
                    break
            if span is None:
                state["verdict"] = "ok_title_no_page_span"
            else:
                names, start, end = span
                ok = any(bqc.norm(n) and (bqc.norm(n) in new_n or new_n in bqc.norm(n))
                         for n in names if n)
                state["verdict"] = "ok" if ok else "wrong_page_outside_span"
        else:
            state["verdict"] = "ok_title_no_page"
        # هل السيرفر فعلًا شايل القيمة الجديدة؟
        state["server_has_new"] = (bqc.norm(current) == new_n)
        verdicts[state["verdict"]] += 1
        out.append(state)

    name = "applied-audit-all.csv" if args.all else "applied-audit.csv"
    with open(os.path.join(OUT, name), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["question_id", "grade", "subject", "field", "old",
                                          "new", "page", "server_value", "verdict",
                                          "server_has_new"])
        w.writeheader()
        w.writerows(out)
    summary = {"sampled": len(out), "of_total": len(applied),
               "verdicts": dict(verdicts),
               "server_missing_new": sum(1 for s in out if not s["server_has_new"]),
               "seed": 20261225}
    json.dump(summary, open(os.path.join(OUT, "applied-audit-all.json" if args.all else "applied-audit.json"), "w"),
              ensure_ascii=False, indent=2)
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
