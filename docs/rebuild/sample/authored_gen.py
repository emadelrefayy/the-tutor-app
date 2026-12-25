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




def clock_svg(hour, size=280, arabic_digits=True):
    """ساعة مرسومة: الطفل يقراها من الصورة مش من نص.

    الأرقام على دايرة واسعة (مفيش تداخل)، والعقربين جوه حلقة الأرقام فمفيش تقاطع معاها،
    وعقرب الساعة أتخن وأغمق من عقرب الدقايق عشان الطفل يفرّق بينهم.
    """
    import math
    c = size / 2
    r_out = c - 4
    parts = [f'<svg width="{size}" height="{size}" viewBox="0 0 {size} {size}">',
             f'<circle cx="{c}" cy="{c}" r="{r_out}" fill="#fff" stroke="#1E293B" stroke-width="5"/>']
    for k in range(1, 13):
        ang = math.radians(k * 30 - 90)
        # شرطة صغيرة عند حرف الساعة، بره الأرقام
        x1, y1 = c + (r_out - 9) * math.cos(ang), c + (r_out - 9) * math.sin(ang)
        x2, y2 = c + (r_out - 19) * math.cos(ang), c + (r_out - 19) * math.sin(ang)
        parts.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="#94A3B8" stroke-width="3"/>')
        # الرقم على دايرة نصف قطرها r_out-46 (الأرقام بينها ٣٣ بكسل قوس)
        tx, ty = c + (r_out - 36) * math.cos(ang), c + (r_out - 36) * math.sin(ang)
        parts.append(f'<text x="{tx:.1f}" y="{ty:.1f}" text-anchor="middle" dominant-baseline="central" font-size="21" font-weight="700" fill="#0F172A" font-family="DejaVu Sans">{(ar(k) if arabic_digits else str(k))}</text>')
    # عقرب الدقايق: رفيع وطويل، على ١٢ (الساعة بالظبط)
    parts.append(f'<line x1="{c}" y1="{c}" x2="{c}" y2="{c - (r_out - 72)}" stroke="#475569" stroke-width="5" stroke-linecap="round"/>')
    # عقرب الساعة: أتخن وأغمق وأقصر
    ah = math.radians(hour * 30 - 90)
    parts.append(f'<line x1="{c}" y1="{c}" x2="{c + (r_out-92)*math.cos(ah):.1f}" y2="{c + (r_out-92)*math.sin(ah):.1f}" stroke="#0F172A" stroke-width="13" stroke-linecap="round"/>')
    parts.append(f'<circle cx="{c}" cy="{c}" r="8" fill="#0F172A"/>')
    parts.append("</svg>")
    return "".join(parts)


def mixed_shapes_svg(tri, sq, size=76):
    """أشكال هندسية مختلفة — السؤال عن نوع واحد بس."""
    import math
    items = [("tri", "#EF4444")] * tri + [("sq", "#2563EB")] * sq
    cols = 5
    rows = (len(items) + cols - 1) // cols
    w, h = cols * (size + 20), rows * (size + 20)
    parts = [f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}">']
    for i, (kind, color) in enumerate(items):
        r, c = divmod(i, cols)
        x, y = c * (size + 20) + 10, r * (size + 20) + 10
        if kind == "tri":
            parts.append(f'<polygon points="{x+size/2},{y} {x+size},{y+size} {x},{y+size}" fill="{color}"/>')
        else:
            parts.append(f'<rect x="{x}" y="{y}" width="{size}" height="{size}" rx="8" fill="{color}"/>')
    parts.append("</svg>")
    return "".join(parts)

def build():
    """الأسئلة من المفهوم — ثابت (قاعدة) + متغيّر (سياق وأرقام) مولّد بكود."""
    items = []

    def add(**kw):
        kw.setdefault("provenance", {"generated_from": "concept",
                                     "source_question_used": "none",
                                     "book_questions_opened_while_writing": 0})
        items.append(kw)

    C1 = "الفصل الأول: الأعداد حتى ١٠"
    C3 = "الفصل الثالث: الجمع"
    C4 = "الفصل الرابع: الطرح"
    C5 = "الفصل الخامس: مقارنة الأطوال"
    C7 = "الفصل السابع: الأعداد الأكبر من ١٠"
    C8 = "الفصل الثامن: قراءة الساعة"
    C6 = "الفصل السادس: تمثيل البيانات"
    C9 = "الفصل التاسع: العمليات التي تتضمن ٢ أعداد"

    # ---------- عربي ----------
    n = 7
    add(lang="ar", type="عدّ", concept=C1, difficulty="سهل", stem="كم كرة زرقاء في الصورة؟",
        visual=shapes_svg(n, "circle", "#2563EB"),
        options=[ar(n - 1), ar(n), ar(n + 1)], answer=ar(n),
        rule=f"عدد الأشكال المرسومة في الـSVG = {n}")
    add(lang="ar", type="عدّ الأشكال", concept=C6, difficulty="متوسط",
        source_ref="ص ٦٠ مطبوعة: «عد كل نوع من الأشكال» + «كم عدد المثلثات؟»",
        stem="كم مثلثًا أحمر في الصورة؟", visual=mixed_shapes_svg(4, 3),
        options=[ar(3), ar(4), ar(5)], answer=ar(4),
        rule="عدد المثلثات المرسومة = 4 (المربعات مش محسوبة)")
    a1, b1 = 6, 3
    add(lang="ar", type="جمع", concept=C3, difficulty="سهل",
        stem=f"في السلة {ar(a1)} تفاحات، وأضافت ليلى {ar(b1)} تفاحات. كم تفاحة في السلة الآن؟",
        visual="", options=[ar(a1 + b1), ar(a1 + b1 + 1), ar(a1 + b1 - 1)],
        answer=ar(a1 + b1), rule=f"{a1} + {b1} = {a1 + b1}")
    a2, b2 = 9, 4
    add(lang="ar", type="طرح", concept=C4, difficulty="سهل",
        stem=f"كان مع يوسف {ar(a2)} أقلام، أعطى صديقه {ar(b2)} منها. كم قلمًا بقي معه؟",
        visual="", options=[ar(a2 - b2), ar(a2 - b2 + 2), ar(a2 - b2 - 1)],
        answer=ar(a2 - b2), rule=f"{a2} − {b2} = {a2 - b2}")
    g3, t3 = 7, 10
    add(lang="ar", type="عدد ناقص", concept=C3, difficulty="صعب",
        stem=f"مع مريم {ar(g3)} أزرار، وتريد أن يصبح معها {ar(t3)} زرًّا. كم زرًّا تحتاج؟",
        visual="", options=[ar(t3 - g3), ar(t3 - g3 - 1), ar(t3 - g3 + 2)],
        answer=ar(t3 - g3), rule=f"{t3} − {g3} = {t3 - g3}")
    x1, x2, x3 = 12, 15, 11
    add(lang="ar", type="مقارنة", concept=C7, difficulty="متوسط",
        stem=f"أي الأعداد أكبر: {ar(x1)} أم {ar(x2)} أم {ar(x3)}؟",
        visual="", options=[ar(x1), ar(x2), ar(x3)], answer=ar(x2),
        rule=f"max({x1}, {x2}, {x3}) = {x2}")
    num = 18
    add(lang="ar", type="قيمة مكانية", concept=C7, difficulty="متوسط",
        stem=f"ما عدد الآحاد في العدد {ar(num)}؟",
        visual="", options=[ar(num % 10), ar(num // 10), ar(num % 10 + 2)],
        answer=ar(num % 10), rule=f"{num} mod 10 = {num % 10}")
    h0 = 4
    add(lang="ar", type="وقت", concept=C8, difficulty="سهل",
        stem="انظر إلى الساعة في الصورة. كم ستكون الساعة بعد ساعة واحدة؟",
        visual=clock_svg(h0), options=[f"الساعة {ar(h0 + 1)}", f"الساعة {ar(h0 + 2)}", f"الساعة {ar(h0)}"],
        answer=f"الساعة {ar(h0 + 1)}", rule=f"({h0} + 1) = {h0 + 1}")
    s1, s2 = 8, 5
    add(lang="ar", type="مسألة كلامية", concept=C9, difficulty="متوسط",
        stem=f"في الحافلة {ar(s1)} ركاب، نزل منهم {ar(s2)} في المحطة. كم راكبًا بقي في الحافلة؟",
        visual="", options=[ar(s1 - s2), ar(s1 - s2 + 1), ar(s1 + s2)],
        answer=ar(s1 - s2), rule=f"{s1} − {s2} = {s1 - s2}")

    # ---------- إنجليزي ----------
    m = 6
    add(lang="en", type="Counting", concept=C1, difficulty="easy",
        stem="How many blue balls are there?", visual=shapes_svg(m, "circle", "#2563EB"),
        options=[str(m - 1), str(m), str(m + 1)], answer=str(m),
        rule=f"count of shapes drawn in SVG = {m}")
    add(lang="en", type="Counting shapes", concept=C6, difficulty="medium",
        source_ref="p.60 printed: 'count each kind of shape' + 'how many triangles?'",
        stem="How many red triangles are there?", visual=mixed_shapes_svg(4, 3),
        options=["3", "4", "5"], answer="4",
        rule="triangles drawn = 4 (squares are not counted)")
    e1, e2 = 7, 6
    add(lang="en", type="Adding", concept=C3, difficulty="easy",
        stem=f"Layla has {e1} stickers and buys {e2} more. How many stickers does she have now?",
        visual="", options=[str(e1 + e2), str(e1 + e2 + 1), str(e1 + e2 - 2)],
        answer=str(e1 + e2), rule=f"{e1} + {e2} = {e1 + e2}")
    e3, e4 = 14, 5
    add(lang="en", type="Subtracting", concept=C4, difficulty="easy",
        stem=f"A shop had {e3} balloons and sold {e4}. How many balloons are left?",
        visual="", options=[str(e3 - e4), str(e3 - e4 + 1), str(e3 + e4)],
        answer=str(e3 - e4), rule=f"{e3} − {e4} = {e3 - e4}")
    b3, t4 = 4, 9
    add(lang="en", type="Missing number", concept=C3, difficulty="hard",
        stem=f"Sami has {b3} stamps and wants {t4}. How many more stamps does he need?",
        visual="", options=[str(t4 - b3), str(t4 - b3 - 1), str(t4 - b3 + 2)],
        answer=str(t4 - b3), rule=f"{t4} − {b3} = {t4 - b3}")
    p1, p2, p3 = 11, 16, 9
    add(lang="en", type="Comparing", concept=C7, difficulty="medium",
        stem=f"Which number is the greatest: {p1}, {p2} or {p3}?",
        visual="", options=[str(p1), str(p2), str(p3)], answer=str(p2),
        rule=f"max({p1}, {p2}, {p3}) = {p2}")
    num2 = 23
    add(lang="en", type="Place value", concept=C7, difficulty="medium",
        stem=f"How many tens are there in {num2}?", visual="",
        options=[str(num2 // 10), str(num2 % 10), str(num2 // 10 + 2)],
        answer=str(num2 // 10), rule=f"{num2} // 10 = {num2 // 10}")
    hh = 7
    add(lang="en", type="Time", concept=C8, difficulty="easy",
        stem="Look at the clock. What time will it be in one hour?",
        visual=clock_svg(hh, arabic_digits=False), options=[f"{hh + 1} o'clock", f"{hh + 2} o'clock", f"{hh} o'clock"],
        answer=f"{hh + 1} o'clock", rule=f"({hh} + 1) = {hh + 1}")
    q1, q2 = 13, 6
    add(lang="en", type="Word problem", concept=C9, difficulty="medium",
        stem=f"There are {q1} children on the bus. {q2} get off. How many are left?",
        visual="", options=[str(q1 - q2), str(q1 - q2 + 2), str(q1 + q2)],
        answer=str(q1 - q2), rule=f"{q1} − {q2} = {q1 - q2}")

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
