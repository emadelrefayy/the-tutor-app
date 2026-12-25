#!/usr/bin/env python3
"""بوابة تحقق أخيرة على التسميات «المؤكدة» قبل ما تتحول لخريطة نهائية.

الفكرة: الاسم لو اتطابق مع عنوان في الكتاب، لازم **صفحة السؤال** تقع في نفس
الفصل/الوحدة اللي العنوان ده تابع لها. لو الصفحة في فصل تاني، يبقى العنوان
اللي اتطابق غلط → الحالة تتنقل لـ«محتاجة عين بشر» ومش تدخل الخريطة.

    python3 tool/bank_name_validate.py
"""
import csv
import importlib.util
import json
import os
import sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("bqc", os.path.join(HERE, "bank_quality_check.py"))
bqc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bqc)

OUT = os.path.join(os.path.dirname(HERE), "docs", "bank-quality")


def title_pages():
    """{اسم ملف الكتاب: {عنوان مطبّع: صفحة}} من ملفات الفهرس اللي فيها أرقام صفحات."""
    root = "/downloads"
    pages = {}
    dirs = [os.path.join(root, "term1_index", "books"), os.path.join(root, "term2_index")]
    for d in dirs:
        if not os.path.isdir(d):
            continue
        for name in os.listdir(d):
            if not name.endswith(".json"):
                continue
            try:
                data = json.load(open(os.path.join(d, name)))
            except Exception:
                continue
            info = data.get("book", {}) if isinstance(data.get("book"), dict) else {}
            fname = info.get("file")
            if not fname:
                continue
            table = {}
            for ch in data.get("chapters") or []:
                for key in ("chapter", "title"):
                    if ch.get(key) and ch.get("page"):
                        table[bqc.norm(ch[key])] = ch["page"]
            for un in data.get("units") or []:
                for key in ("unit", "title"):
                    if un.get(key) and un.get("page"):
                        table[bqc.norm(un[key])] = un["page"]
                for les in un.get("lessons") or un.get("items") or []:
                    for key in ("title", "lesson", "name"):
                        if les.get(key) and les.get(key) and les.get("page"):
                            table[bqc.norm(les[key])] = les["page"]
            pages[fname] = table
            for alias in info.get("aliases") or []:
                pages[alias] = table
    return pages


def main():
    data = bqc.fetch_pack("/workspace/pack_v99.json")
    by = {q["id"]: q for q in data["questions"]}
    books, merged, by_file = bqc.load_index()
    tpages = title_pages()

    rows = list(csv.DictReader(open(os.path.join(OUT, "name-review.csv"))))
    final, demoted = [], []
    for r in rows:
        q = by.get(r["question_id"])
        if not q or r["verdict"] != "confirmed":
            continue
        src = (q.get("source_book") or "").strip()
        book = by_file.get(src)
        table = tpages.get(src, {})
        page = q.get("source_page")
        reason = "ok"
        if book and page:
            span = None
            for names, start, end in book.get("spans", []):
                if start is not None and end is not None and start <= page < end:
                    span = (names, start, end)
                    break
            tpage = table.get(bqc.norm(r["book_title"]))
            if span and tpage is not None:
                names, start, end = span
                normed = [bqc.norm(n) for n in names if n]
                inside_title = (start <= tpage < end)
                name_matches_span = any(n and (n in bqc.norm(r["book_title"])
                                               or bqc.norm(r["book_title"]) in n)
                                        for n in normed)
                if not (inside_title or name_matches_span):
                    reason = (f"صفحة السؤال {page} في فصل ({start}–{end - 1}) "
                              f"والعنوان صفحته {tpage}")
        if reason == "ok":
            final.append(r)
        else:
            r["reason"] = reason
            demoted.append(r)

    with open(os.path.join(OUT, "label-map-final.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["question_id", "field", "old_value", "new_value"])
        for r in final:
            w.writerow([r["question_id"], r["field"], r["bank_name"], r["book_title"]])

    pairs = {(r["field"], r["bank_name"], r["book_title"]) for r in final}
    summary = {"confirmed_before_gate": len(final) + len(demoted),
               "final_questions": len(final), "final_distinct_pairs": len(pairs),
               "demoted_to_human": len(demoted),
               "by_field": dict(Counter(r["field"] for r in final))}
    json.dump(summary, open(os.path.join(OUT, "label-map-final.json"), "w"),
              ensure_ascii=False, indent=2)
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    for r in demoted[:5]:
        print("demoted:", r["question_id"], "|", r["reason"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
