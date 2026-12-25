#!/usr/bin/env python3
"""تنفيذ البند ٣ على الباقة النشطة: توحيد أسماء الوحدات/الدروس.

بيقرا الخريطة من docs/bank-quality/label-map.csv، وبيتأكد إن قيم السيرفر
الحالية مطابقة للـ«قبل» في الخريطة، وبعدين بيطبّق التعديلات على دفعات.
بعد التطبيق بيتحقق: عدد الأسئلة زي ما هو، وعدد الصفوف اللي اتغيرت = عدد
التغييرات بالظبط. لو أي رقم مش مطابق بيرجع بالـrollback فورًا.

    python3 tool/apply_label_fix.py --dry-run
    python3 tool/apply_label_fix.py --apply
"""
import csv
import json
import sys
import urllib.error
import urllib.request
from collections import defaultdict

URL = "https://igsypezujfzumipfncmy.supabase.co"
SK = open("/home/sandbox/.vault/supabase-service-role-the-tutor-f66c7e/password").read().strip()
PACK = "8f4a18fe-b6ef-4ba0-acc5-21e7ed57278c"
MAP = "docs/bank-quality/label-map.csv"
EXPECTED_TOTAL = 37296


def call(method, path, body=None, prefer=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(URL + path, data=data, method=method)
    for k, v in {"apikey": SK, "Authorization": "Bearer " + SK,
                 "Content-Type": "application/json",
                 "Accept-Profile": "v2", "Content-Profile": "v2"}.items():
        req.add_header(k, v)
    if prefer:
        req.add_header("Prefer", prefer)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw.strip() else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def fetch_all():
    rows, offset, page = [], 0, 1000
    while True:
        st, chunk = call("GET", f"/rest/v1/questions?select=id,unit,lesson&pack_id=eq.{PACK}"
                                f"&order=id&limit={page}&offset={offset}")
        if st != 200:
            raise RuntimeError(f"فشل قراءة الأسئلة: {st} {chunk}")
        rows.extend(chunk)
        if len(chunk) < page:
            break
        offset += page
    return rows


def snapshot_hash(rows):
    import hashlib
    h = hashlib.md5()
    for r in sorted(rows, key=lambda x: x["id"]):
        h.update(f"{r['id']}|{r.get('unit') or ''}|{r.get('lesson') or ''}\n".encode())
    return h.hexdigest()


def apply_changes(changes):
    """بيقسم التغييرات على دفعات: كل دفعة = قيمة جديدة واحدة + معرّفاتها."""
    groups = defaultdict(list)
    for c in changes:
        groups[(c["field"], c["new_value"])].append(c["question_id"])
    done = 0
    for (field, value), ids in groups.items():
        for i in range(0, len(ids), 200):
            chunk = ids[i:i + 200]
            st, out = call("PATCH", f"/rest/v1/questions?id=in.({','.join(chunk)})",
                           {field: value}, prefer="return=minimal")
            if st not in (200, 204):
                raise RuntimeError(f"فشل تعديل {field}: {st} {out}")
            done += len(chunk)
    return done


def main():
    dry = "--apply" not in sys.argv
    global MAP
    if "--map" in sys.argv:
        MAP = sys.argv[sys.argv.index("--map") + 1]
    changes = list(csv.DictReader(open(MAP)))
    print(f"تغييرات في الخريطة: {len(changes)}")

    rows = fetch_all()
    print(f"أسئلة على السيرفر قبل: {len(rows)}")
    if len(rows) != EXPECTED_TOTAL:
        print(f"!! العدد مش {EXPECTED_TOTAL} — وقفت.")
        return 1
    current = {r["id"]: r for r in rows}
    before_hash = snapshot_hash(rows)
    json.dump({"hash": before_hash, "rows": rows}, open("/tmp/label_before.json", "w"),
              ensure_ascii=False)

    # كل «قبل» في الخريطة لازم يطابق اللي على السيرفر فعلًا
    mismatched = [c for c in changes
                  if (current.get(c["question_id"], {}).get(c["field"]) or "") != c["old_value"]]
    print(f"تغييرات قيمتها الحالية مش مطابقة للخريطة: {len(mismatched)}")
    if mismatched:
        print("مثال:", mismatched[0])
        print("!! في تعارض — مش هعدّل حاجة.")
        return 1

    if dry:
        print("تشغيل تجريبي (dry-run): مش هعدّل حاجة. استخدم --apply للتنفيذ.")
        return 0

    applied = apply_changes(changes)
    print(f"اتعدّل: {applied}")

    after = fetch_all()
    after_hash = snapshot_hash(after)
    current_after = {r["id"]: r for r in after}
    changed_rows = {c["question_id"] for c in changes}
    actually_changed = {qid for qid in changed_rows
                        if current[qid] != current_after.get(qid)}

    print(f"أسئلة على السيرفر بعد: {len(after)}")
    print(f"أسئلة اتغيرت فعلًا: {len(actually_changed)} من {len(changed_rows)}")
    ok = (len(after) == EXPECTED_TOTAL and applied == len(changes)
          and len(actually_changed) == len(changed_rows))
    print("النتيجة:", "مطابقة ✅" if ok else "مش مطابقة ❌")
    if not ok:
        print("برجع بالـrollback...")
        undo = [{"question_id": c["question_id"], "field": c["field"],
                 "new_value": c["old_value"]} for c in changes]
        apply_changes(undo)
        back = fetch_all()
        print("بعد الرجوع — بصمة مطابقة للأصل:",
              snapshot_hash(back) == before_hash)
        return 1
    print("بصمة قبل:", before_hash)
    print("بصمة بعد:", after_hash)
    return 0


if __name__ == "__main__":
    sys.exit(main())
