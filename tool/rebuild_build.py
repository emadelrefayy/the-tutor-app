#!/usr/bin/env python3
"""بناء نموذج إعادة البناء: قصّ صور التمارين من صفحات كتاب الوزارة + سجلات موثّقة.

كل سجل لازم يكون فيه: الكتاب، الصفحة المطبوعة، تعليمة الكتاب بالحرف، الإجابة
من الكتاب (صفحة + جملة)، وصورة مقصوصة من الصفحة نفسها. مفيش تأليف.

    python3 tool/rebuild_build.py docs/rebuild/g1_math_t1.json

ملف الإدخال: {"book_file": "...", "pdf_offset": 5, "items": [...]}
كل item: {"id","unit","lesson","source_page","source_sentence","prompt","kind",
          "pdf_page","crop":[x0,y0,x1,y1] (نسب ٠–١),"answer","answer_page","answer_sentence"}
"""
import hashlib
import json
import os
import subprocess
import sys
import urllib.error
import urllib.request

ROOT = "/downloads"
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                       "docs", "rebuild")
IMG_DIR = os.path.join(OUT_DIR, "images")
DPI = 200

URL = "https://igsypezujfzumipfncmy.supabase.co"
SK = open("/home/sandbox/.vault/supabase-service-role-the-tutor-f66c7e/password").read().strip()
BUCKET = "bank-rebuild"


def storage(path, data=None, method="POST", ctype="application/octet-stream"):
    req = urllib.request.Request(URL + path, data=data, method=method)
    req.add_header("apikey", SK)
    req.add_header("Authorization", "Bearer " + SK)
    req.add_header("Content-Type", ctype)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read().decode()
            return r.status, raw
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200]


def ensure_bucket():
    code, body = storage("/storage/v1/bucket", json.dumps(
        {"id": BUCKET, "name": BUCKET, "public": False}).encode(), ctype="application/json")
    return code in (200, 201, 409) or "already exists" in str(body)


def upload(local, remote):
    with open(local, "rb") as f:
        blob = f.read()
    code, body = storage(f"/storage/v1/object/{BUCKET}/{remote}", blob, method="POST",
                         ctype="image/png")
    if code not in (200, 201):
        code, body = storage(f"/storage/v1/object/{BUCKET}/{remote}", blob, method="PUT",
                             ctype="image/png")
    return code, body


def render(pdf, page):
    out = f"/tmp/rb_{os.path.basename(pdf)}_{page}"
    if not os.path.exists(out + ".png"):
        subprocess.run(["pdftoppm", "-f", str(page), "-l", str(page), "-r", str(DPI),
                        "-png", "-singlefile", pdf, out], check=True)
    return out + ".png"


def crop(src, box, dest):
    from PIL import Image
    im = Image.open(src)
    w, h = im.size
    x0, y0, x1, y1 = box
    part = im.crop((int(x0 * w), int(y0 * h), int(x1 * w), int(y1 * h)))
    part = part.resize((part.width * 2, part.height * 2), Image.LANCZOS)
    part.save(dest)


def main():
    spec = json.load(open(sys.argv[1]))
    pdf = os.path.join("/downloads/books2526", spec["book_file"])
    os.makedirs(IMG_DIR, exist_ok=True)
    print("bucket:", ensure_bucket())
    out = []
    for it in spec["items"]:
        pdf_page = it.get("pdf_page") or (it["source_page"] + spec.get("pdf_offset", 0))
        src = render(pdf, pdf_page)
        name = it["id"].lower().replace("-", "_") + ".png"
        dest = os.path.join(IMG_DIR, name)
        crop(src, it["crop"], dest)
        rec = {
            "id": it["id"], "grade": spec.get("grade", 1), "term": spec.get("term", 1),
            "subject": spec.get("subject", "math"), "lang": spec.get("lang", "ar"),
            "unit": it["unit"], "lesson": it["lesson"],
            "source_book": spec["book_file"], "source_page": it["source_page"],
            "source_sentence": it["source_sentence"], "kind": it["kind"],
            "image_source": "book_scan",
            "image_path": f"rebuild/images/{name}",
            "image_storage": None,
            "image_sha256": hashlib.sha256(open(dest, "rb").read()).hexdigest(),
            "prompt": it["prompt"],
            "answer": {"value": it["answer"], "source_page": it["answer_page"],
                       "source_sentence": it["answer_sentence"]},
            "documented": True,
        }
        remote = f"{spec.get('grade',1)}/math/t1/{name}"
        code, _body = upload(dest, remote)
        rec["image_storage"] = f"{BUCKET}/{remote}" if code in (200, 201) else f"upload_failed_{code}"
        out.append(rec)
    bank = os.path.join(OUT_DIR, "g1_math_t1_bank.json")
    old = []
    if os.path.exists(bank):
        old = [r for r in json.load(open(bank))
               if r["id"] not in {o["id"] for o in out}]
    json.dump(old + out, open(bank, "w"), ensure_ascii=False, indent=1)
    print(f"سجلات: {len(out)} — إجمالي الملف: {len(old) + len(out)}")


if __name__ == "__main__":
    main()
