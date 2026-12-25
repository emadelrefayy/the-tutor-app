#!/usr/bin/env python3
"""يجهّز توحيد تسميات الوحدات/الدروس (البند ٣) — من غير أي لمس للسيرفر.

بيقرا الباقة النشطة من الكاش المحلي، ويطلّع:
  • docs/bank-quality/label-map.csv        خريطة التغيير (سؤال → الاسم الصح)
  • docs/bank-quality/label-fix.sql        السكربت اللي هيتنفّذ (UPDATE واحد)
  • docs/bank-quality/label-rollback.sql   ملف الرجوع (بيرجّع الأسماء القديمة)

وبعدين بيتجرّب على **نسخة محلية** من جدول الأسئلة (Postgres محلي):
بيطبّق التعديل، بيتأكد من عدد الصفوف، بيرجّع بالـrollback، وبيتأكد إن
مفيش فرق. مفيش أي اتصال بمشروع Supabase هنا.
"""
import csv
import json
import os
import re
import subprocess
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bank_quality_check as chk  # noqa: E402

DSN = "host=127.0.0.1 port=55432 user=postgres dbname=bank_test"
OUT = "docs/bank-quality"


def psql(sql, dsn=DSN, tuples=True):
    args = ["/usr/bin/psql", dsn]
    if tuples:
        args += ["-tA"]
    # الملفات الكبيرة بتتقرا من ملف، مش من سطر أوامر (Argument list too long).
    if len(sql) > 4000:
        path = "/tmp/bank_test_stmt.sql"
        open(path, "w").write(sql)
        args += ["-v", "ON_ERROR_STOP=1", "-f", path]
    else:
        args += ["-v", "ON_ERROR_STOP=1", "-c", sql]
    r = subprocess.run(args, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(r.stderr)
    return r.stdout.strip()


def load_original_titles():
    """(grade, term, subject) → [(original_title, normalized)] من فهارس الكتب."""
    out = defaultdict(list)
    root = "/downloads"

    def add(grade, term, subject, title):
        if grade and subject and title:
            out[(grade, term, subject)].append((title, chk.norm(title)))

    def walk(book, grade, term, subject):
        for unit in book.get("units", []) or []:
            head = unit.get("unit") or unit.get("heading") or unit.get("name")
            title = unit.get("title") or unit.get("unit_title")
            add(grade, term, subject, head)
            add(grade, term, subject, title)
            if head and title:
                add(grade, term, subject, f"{head}: {title}")
            for item in unit.get("items", []) or []:
                add(grade, term, subject, item.get("title"))
                add(grade, term, subject, item.get("concept"))
            for lesson in unit.get("lessons", []) or []:
                add(grade, term, subject, lesson.get("title"))
                add(grade, term, subject, lesson.get("lesson"))
        for ch in book.get("chapters", []) or []:
            add(grade, term, subject, ch.get("chapter"))
            add(grade, term, subject, ch.get("title"))
            if ch.get("chapter") and ch.get("title"):
                add(grade, term, subject, f"{ch.get('chapter')}: {ch.get('title')}")

    t1 = os.path.join(root, "term1_index")
    manifest = {}
    mpath = os.path.join(t1, "_manifest.json")
    if os.path.exists(mpath):
        for b in json.load(open(mpath)):
            manifest[b["file"].replace(".pdf", ".json")] = b
    books_dir = os.path.join(t1, "books")
    if os.path.isdir(books_dir):
        for name in os.listdir(books_dir):
            if not name.endswith(".json"):
                continue
            data = json.load(open(os.path.join(books_dir, name)))
            meta = manifest.get(name, {})
            info = data.get("book", {}) if isinstance(data.get("book"), dict) else {}
            grade = info.get("grade") or meta.get("grade")
            if grade is None:
                m = re.match(r"g(\d+)_", name)
                grade = int(m.group(1)) if m else None
            subject = chk._subject_slug(info.get("subject_key"), info.get("subject_ar"),
                                        meta.get("subject"))
            walk(data, grade, 1, subject)

    t2 = os.path.join(root, "term2_index")
    if os.path.isdir(t2):
        for name in os.listdir(t2):
            if not name.endswith(".json") or "_manifest" in name:
                continue
            data = json.load(open(os.path.join(t2, name)))
            grade = data.get("grade")
            if grade is None:
                m = re.match(r"g(\d+)_", name)
                grade = int(m.group(1)) if m else None
            walk(data, grade, 2, chk._subject_slug(data.get("subject")))
    return out


def best_title(value, titles):
    """أقرب عنوان في الفهرس للقيمة دي: (العنوان الأصلي، عدد الكلمات المشتركة)."""
    mine = chk.content_words(value)
    if not mine:
        return None, 0
    best, best_score = None, 0
    for original, normed in titles:
        shared = len(mine & chk.content_words(normed))
        if shared > best_score:
            best, best_score = original, shared
    return best, best_score


def sql_quote(text):
    return "'" + (text or "").replace("'", "''") + "'"


def main():
    pack = json.load(open("/tmp/pack_v99.json"))["questions"]
    titles = load_original_titles()
    book_index, _ = chk.load_index()   # مرة واحدة، مش لكل سؤال

    changes = []   # (id, field, old, new)
    for q in pack:
        if (q.get("source_kind") or "") == "assessment":
            continue
        key = (q.get("grade"), q.get("term"), q.get("subject_id"))
        pool = titles.get(key) or []
        if not pool:
            continue
        book = book_index.get(key)
        for field in ("unit", "lesson"):
            value = q.get(field) or ""
            if not value:
                continue
            if chk.in_index(chk.norm(value), book["titles"] if book else set()):
                continue
            candidate, score = best_title(value, pool)
            if candidate and score >= 2 and chk.norm(candidate) != chk.norm(value):
                changes.append((q["id"], field, value, candidate))

    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "label-map.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["question_id", "field", "old_value", "new_value"])
        w.writerows(changes)

    def sql_for(rows, from_idx, to_idx):
        values = ",\n  ".join(
            f"({sql_quote(r[0])}, {sql_quote(r[to_idx])})" for r in rows)
        parts = []
        for field in ("unit", "lesson"):
            sub = [r for r in rows if r[1] == field]
            if not sub:
                continue
            vals = ",\n  ".join(f"({sql_quote(r[0])}, {sql_quote(r[to_idx])})" for r in sub)
            parts.append(
                f"update v2.questions q\n"
                f"   set {field} = m.new_value\n"
                f"  from (values\n  {vals}\n  ) as m(question_id, new_value)\n"
                f" where q.id = m.question_id;")
        return "\n\n".join(parts)

    with open(os.path.join(OUT, "label-fix.sql"), "w") as f:
        f.write("-- توحيد تسميات الوحدات/الدروس مع فهرس الكتاب (البند ٣)\n")
        f.write(f"-- عدد التغييرات: {len(changes)}\n")
        f.write("-- قراءة الخريطة: label-map.csv · الرجوع: label-rollback.sql\n")
        f.write("begin;\n\n")
        f.write(sql_for(changes, 2, 3))
        f.write("\n\ncommit;\n")

    with open(os.path.join(OUT, "label-rollback.sql"), "w") as f:
        f.write("-- رجوع توحيد التسميات: بيرجّع الأسماء القديمة بالحرف\n")
        f.write("begin;\n\n")
        f.write(sql_for(changes, 3, 2))
        f.write("\n\ncommit;\n")

    print(f"تغييرات: {len(changes)}")
    by_field = defaultdict(int)
    for c in changes:
        by_field[c[1]] += 1
    print("بالنوع:", dict(by_field))

    # ---- تجربة على نسخة محلية ----
    try:
        psql("drop database if exists bank_test", dsn="host=127.0.0.1 port=55432 user=postgres dbname=postgres")
        psql("create database bank_test", dsn="host=127.0.0.1 port=55432 user=postgres dbname=postgres")
        psql("create schema if not exists v2; create table v2.questions (id text primary key, unit text, lesson text);")
        rows = [(q["id"], q.get("unit") or "", q.get("lesson") or "") for q in pack]
        values = ",".join(f"({sql_quote(r[0])},{sql_quote(r[1])},{sql_quote(r[2])})" for r in rows)
        psql("insert into v2.questions (id, unit, lesson) values " + values + ";")
        before = psql("select count(*) from v2.questions;")
        snapshot = psql("select md5(string_agg(id||'|'||unit||'|'||lesson, E'\\n' order by id)) from v2.questions;")

        psql(open(os.path.join(OUT, "label-fix.sql")).read())
        after_rows = psql("select count(*) from v2.questions;")
        changed = psql("select count(*) from v2.questions where false;")  # placeholder
        psql(open(os.path.join(OUT, "label-rollback.sql")).read())
        restored = psql("select md5(string_agg(id||'|'||unit||'|'||lesson, E'\\n' order by id)) from v2.questions;")

        print("صفوف قبل/بعد:", before, after_rows)
        print("بعد الرجوع مطابق للأصل:", restored == snapshot)
        if restored != snapshot:
            print("!! الرجوع مش مطابق — مينفعش يتنفّذ")
            return 1
    except Exception as e:
        print("تعذّر التجربة المحلية:", e)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
