#!/usr/bin/env python3
"""مولّد عيّنة أسئلة مؤلَّفة — رياضيات أولى ابتدائي ترم أول (عربي + إنجليزي).

كل سؤال مؤلَّف بصياغتنا: الرسم بيتولّد بكود، والإجابة بتتحسب بقاعدة آلية
مسجّلة مع السؤال، والكتاب مش مصدر نسخ.

بيطلع: questions.json + كارت HTML لكل سؤال (شكل الطالب) + سكرين شوت PNG.
"""
import json
import os
import random
import subprocess

OUT = "/downloads/authored-sample"
CARDS = os.path.join(OUT, "cards")
SHOTS = os.path.join(OUT, "shots")
AR = "٠١٢٣٤٥٦٧٨٩"


def ar(n):
    return "".join(AR[int(d)] if d.isdigit() else d for d in str(n))


def shapes_svg(count, kind="circle", color="#3B82F6", size=86):
    """رسم عدد من الأشكال — الرسم هو نفسه مصدر الإجابة."""
    cols = 5 if count > 4 else count
    rows = (count + cols - 1) // cols
    w = cols * (size + 18)
    h = rows * (size + 18)
    parts = [f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}">']
    for i in range(count):
        r, c = divmod(i, cols)
        x = c * (size + 18) + 10
        y = r * (size + 18) + 10
        if kind == "circle":
            parts.append(f'<circle cx="{x+size/2}" cy="{y+size/2}" r="{size/2}" fill="{color}"/>')
        elif kind == "star":
            pts = []
            import math
            for k in range(10):
                rad = size / 2 if k % 2 == 0 else size / 5
                ang = -math.pi / 2 + k * math.pi / 5
                pts.append(f"{x+size/2+rad*math.cos(ang):.1f},{y+size/2+rad*math.sin(ang):.1f}")
            parts.append(f'<polygon points="{" ".join(pts)}" fill="{color}"/>')
        elif kind == "square":
            parts.append(f'<rect x="{x}" y="{y}" width="{size}" height="{size}" rx="8" fill="{color}"/>')
        else:  # apple-ish
            parts.append(f'<circle cx="{x+size/2}" cy="{y+size/2}" r="{size/2}" fill="{color}"/>')
            parts.append(f'<rect x="{x+size/2-3}" y="{y-6}" width="6" height="12" fill="#16A34A"/>')
    parts.append("</svg>")
    return "".join(parts)


def build():
    """الأسئلة بتتولّد من المفهوم (اسم الفصل من فهرس المنهج) — مش من أي سؤال في الكتاب."""
    items = []

    def add(**kw):
        kw.setdefault("provenance", {
            "generated_from": "concept",
            "source_question_used": "none",
            "book_questions_opened_while_writing": 0,
        })
        items.append(kw)

    C1 = "الفصل الأول: الأعداد حتى ١٠"
    C2 = "الفصل الثاني: ما هو الموقع؟"
    C3 = "الفصل الثالث: الجمع"
    C4 = "الفصل الرابع: الطرح"
    C5 = "الفصل الخامس: مقارنة الأطوال"
    C6 = "الفصل السادس: تمثيل البيانات"
    C7 = "الفصل السابع: الأعداد الأكبر من ١٠"
    C8 = "الفصل الثامن: قراءة الساعة"
    C9 = "الفصل التاسع: العمليات التي تتضمن ٢ أعداد"

    # ---------- عربي ----------
    n = 7
    add(lang="ar", type="عدّ", concept=C1, stem="كم كرة زرقاء في الصورة؟",
        visual=shapes_svg(n, "circle", "#2563EB"), options=[ar(n - 1), ar(n), ar(n + 1)],
        answer=ar(n), rule=f"عدد الأشكال المرسومة في الـSVG = {n} (الرسم هو مصدر الإجابة)")
    a1, b1 = 6, 3
    add(lang="ar", type="جمع", concept=C3, stem=f"في السلة {ar(a1)} تفاحات، وأضافت ليلى {ar(b1)} تفاحات. كم تفاحة في السلة الآن؟",
        visual="", options=[ar(a1 + b1), ar(a1 + b1 + 1), ar(a1 + b1 - 1)],
        answer=ar(a1 + b1), rule=f"{a1} + {b1} = {a1 + b1}")
    a2, b2 = 9, 4
    add(lang="ar", type="طرح", concept=C4, stem=f"كان مع يوسف {ar(a2)} أقلام، استخدم {ar(b2)} منها. كم قلمًا بقي مع يوسف؟",
        visual="", options=[ar(a2 - b2), ar(a2 - b2 + 2), ar(a2 - b2 - 1)],
        answer=ar(a2 - b2), rule=f"{a2} − {b2} = {a2 - b2}")
    x1, x2 = 12, 15
    add(lang="ar", type="مقارنة", concept=C7, stem=f"أي العددين أكبر: {ar(x1)} أم {ar(x2)}؟",
        visual="", options=[ar(x1), ar(x2)], answer=ar(x2), rule=f"max({x1}, {x2}) = {x2}")
    num = 18
    add(lang="ar", type="قيمة مكانية", concept=C7, stem=f"كم آحادًا في العدد {ar(num)}؟",
        visual="", options=[ar(num % 10), ar(num // 10), ar(num % 10 + 2)],
        answer=ar(num % 10), rule=f"{num} mod 10 = {num % 10}")
    s1, s2 = 8, 5
    add(lang="ar", type="مسألة كلامية", concept=C9, stem=f"في الحافلة {ar(s1)} ركاب، نزل منهم {ar(s2)} في المحطة. كم راكبًا بقي في الحافلة؟",
        visual="", options=[ar(s1 - s2), ar(s1 - s2 + 1), ar(s1 + s2)],
        answer=ar(s1 - s2), rule=f"{s1} − {s2} = {s1 - s2}")
    h0 = 4
    add(lang="ar", type="وقت", concept=C8, stem="تشير عقارب الساعة إلى الرابعة تمامًا. كم ستكون الساعة بعد ساعة واحدة؟",
        visual="", options=[ar(h0 + 1), ar(h0 + 2), ar(h0)], answer=ar(h0 + 1),
        rule=f"({h0} + 1) = {h0 + 1}")
    n2 = 9
    add(lang="ar", type="عدّ", concept=C7, stem="كم نجمة صفراء في الصورة؟",
        visual=shapes_svg(n2, "star", "#F59E0B"), options=[ar(n2), ar(n2 + 1), ar(n2 - 2)],
        answer=ar(n2), rule=f"عدد النجوم المرسومة = {n2}")
    g3, t3 = 7, 10
    add(lang="ar", type="جمع", concept=C3, stem=f"عند مريم {ar(g3)} أزرار، وتريد أن يصبح معها {ar(t3)} أزرار. كم زرارًا تحتاج مريم؟",
        visual="", options=[ar(t3 - g3), ar(t3 - g3 - 1), ar(t3 - g3 + 2)],
        answer=ar(t3 - g3), rule=f"{t3} − {g3} = {t3 - g3}")
    L1, L2 = 6, 9
    add(lang="ar", type="مقارنة", concept=C5, stem=f"طول مسطرة كريم {ar(L1)} سنتيمترات، وطول مسطرة سلمى {ar(L2)} سنتيمترات. أي المسطرتين أطول؟",
        visual="", options=["مسطرة كريم", "مسطرة سلمى"], answer="مسطرة سلمى",
        rule=f"max({L1}, {L2}) = {L2} → مسطرة سلمى")

    # ---------- إنجليزي ----------
    m = 6
    add(lang="en", type="Counting", concept=C1, stem="How many blue balls can you see?",
        visual=shapes_svg(m, "circle", "#2563EB"), options=[str(m - 1), str(m), str(m + 1)],
        answer=str(m), rule=f"count of shapes drawn in SVG = {m} (the drawing is the answer source)")
    e1, e2 = 7, 6
    add(lang="en", type="Adding", concept=C3, stem=f"Layla has {e1} stickers and buys {e2} more. How many stickers does she have now?",
        visual="", options=[str(e1 + e2), str(e1 + e2 + 1), str(e1 + e2 - 2)],
        answer=str(e1 + e2), rule=f"{e1} + {e2} = {e1 + e2}")
    e3, e4 = 14, 5
    add(lang="en", type="Subtracting", concept=C4, stem=f"A shop had {e3} balloons and sold {e4}. How many balloons are left?",
        visual="", options=[str(e3 - e4), str(e3 - e4 + 1), str(e3 + e4)],
        answer=str(e3 - e4), rule=f"{e3} − {e4} = {e3 - e4}")
    p1, p2 = 11, 16
    add(lang="en", type="Comparing", concept=C7, stem=f"Which number is smaller: {p1} or {p2}?",
        visual="", options=[str(p1), str(p2)], answer=str(min(p1, p2)),
        rule=f"min({p1}, {p2}) = {min(p1, p2)}")
    num2 = 23
    add(lang="en", type="Place value", concept=C7, stem=f"In the number {num2}, how many tens are there?",
        visual="", options=[str(num2 // 10), str(num2 % 10), str(num2 // 10 + 1)],
        answer=str(num2 // 10), rule=f"{num2} // 10 = {num2 // 10}")
    q1, q2 = 13, 6
    add(lang="en", type="Word problem", concept=C9, stem=f"There are {q1} children on the bus. {q2} of them get off. How many children are still on the bus?",
        visual="", options=[str(q1 - q2), str(q1 - q2 + 2), str(q1 + q2)],
        answer=str(q1 - q2), rule=f"{q1} − {q2} = {q1 - q2}")
    hh = 7
    add(lang="en", type="Time", concept=C8, stem=f"The clock shows {hh} o'clock. What time will it be after one hour?",
        visual="", options=[str(hh + 1), str(hh + 2), str(hh)], answer=str(hh + 1),
        rule=f"({hh} + 1) = {hh + 1}")
    n5 = 8
    add(lang="en", type="Counting", concept=C7, stem="How many yellow stars are there?",
        visual=shapes_svg(n5, "star", "#F59E0B"), options=[str(n5), str(n5 - 1), str(n5 + 2)],
        answer=str(n5), rule=f"count of stars drawn in SVG = {n5}")
    f1, f2 = 4, 9
    add(lang="en", type="Adding", concept=C3, stem=f"Sami read {f1} pages on Saturday and {f2} pages on Sunday. How many pages did he read in total?",
        visual="", options=[str(f1 + f2), str(f1 + f2 - 1), str(f1 + f2 + 2)],
        answer=str(f1 + f2), rule=f"{f1} + {f2} = {f1 + f2}")
    r1, r2 = 5, 12
    add(lang="en", type="Comparing", concept=C5, stem=f"A blue ribbon is {r1} cm long and a red ribbon is {r2} cm long. Which ribbon is longer?",
        visual="", options=["the blue ribbon", "the red ribbon"], answer="the red ribbon",
        rule=f"max({r1}, {r2}) = {r2} → the red ribbon")

    for i, it in enumerate(items, 1):
        it["id"] = f"S-G1-M-T1-{i:02d}"
        it["grade"], it["term"], it["subject"] = 1, 1, "math"
        it["origin"] = "authored"
    return items


def card_html(it, idx):
    rtl = it["lang"] == "ar"
    d = "rtl" if rtl else "ltr"
    dirn = "dir='rtl'" if rtl else "dir='ltr'"
    opts = "".join(
        f"<div class='opt'><span class='bullet'>{chr(65+j) if not rtl else ['أ','ب','ج','د'][j]}</span>{o}</div>"
        for j, o in enumerate(it["options"]))
    return f"""<!doctype html><html lang="{it['lang']}" {dirn}><head><meta charset="utf-8">
<style>
  @page {{ size: 720px 1000px; margin: 0; }}
  body {{ margin:0; background:#F8FAFC; font-family:'Cairo','Noto Naskh Arabic','DejaVu Sans',sans-serif;
         color:#0F172A; direction:{d}; }}
  .wrap {{ width:720px; height:1000px; padding:28px; box-sizing:border-box; display:flex; flex-direction:column; }}
  .top {{ display:flex; justify-content:space-between; align-items:center; margin-bottom:18px; }}
  .chip {{ background:#E2E8F0; color:#1E293B; padding:6px 14px; border-radius:999px; font-size:15px; }}
  .num {{ color:#64748B; font-size:15px; }}
  .card {{ background:#fff; border:1px solid #E2E8F0; border-radius:22px; padding:26px; flex:1;
           box-shadow:0 6px 18px rgba(15,23,42,.06); display:flex; flex-direction:column;
           justify-content:center; }}
  .stem {{ font-size:32px; line-height:1.6; font-weight:700; margin-bottom:10px; text-align:center; }}
  .visual {{ display:flex; justify-content:center; align-items:center; margin:14px 0 6px; }}
  .opts {{ margin-top:34px; display:flex; flex-direction:column; gap:12px; }}
  .opt {{ border:2px solid #CBD5E1; border-radius:16px; padding:14px 18px; font-size:24px;
          display:flex; align-items:center; gap:12px; background:#fff; }}
  .bullet {{ width:34px; height:34px; border-radius:50%; background:#EFF6FF; color:#1D4ED8;
             display:flex; align-items:center; justify-content:center; font-size:17px; font-weight:700; }}
  .foot {{ margin-top:16px; color:#94A3B8; font-size:13px; text-align:center; }}
</style></head><body><div class="wrap">
  <div class="top"><div class="chip">{'رياضيات · الصف الأول' if rtl else 'Math · Grade 1'}</div>
  <div class="num">{('سؤال ' + ar(idx)) if rtl else ('Question ' + str(idx))}</div></div>
  <div class="card">
    <div class="stem">{it['stem']}</div>
    <div class="visual">{it['visual']}</div>
    <div class="opts">{opts}</div>
  </div>
  <div class="foot">{'اختر إجابة واحدة' if rtl else 'Choose one answer'}</div>
</div></body></html>"""


def main():
    os.makedirs(CARDS, exist_ok=True)
    os.makedirs(SHOTS, exist_ok=True)
    items = build()
    json.dump(items, open(os.path.join(OUT, "questions.json"), "w"), ensure_ascii=False, indent=1)
    for i, it in enumerate(items, 1):
        html_path = os.path.join(CARDS, f"q{i:02d}.html")
        open(html_path, "w").write(card_html(it, i))
        shot = os.path.join(SHOTS, f"q{i:02d}.png")
        subprocess.run(["google-chrome", "--headless", "--disable-gpu", "--no-sandbox",
                        "--hide-scrollbars", "--window-size=720,1000",
                        f"--screenshot={shot}", f"file://{html_path}"],
                       capture_output=True)
    print("cards:", len(items))


if __name__ == "__main__":
    main()
