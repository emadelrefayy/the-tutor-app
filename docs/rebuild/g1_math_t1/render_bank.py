#!/usr/bin/env python3
"""رسم كروت أسئلة البنك من bank.json — نفس شكل العيّنة."""
import importlib.util, json, os, subprocess, sys

spec = importlib.util.spec_from_file_location("g", "/workspace/authored_gen.py")
g = importlib.util.module_from_spec(spec); spec.loader.exec_module(g)

BANK = "/downloads/exam_night/docs/rebuild/g1_math_t1/bank.json"
OUT = "/downloads/bank-g1"
ids = sys.argv[1:] or None

bank = json.load(open(BANK))
sel = [q for q in bank if (not ids or q["id"] in ids)]
os.makedirs(f"{OUT}/cards", exist_ok=True)
os.makedirs(f"{OUT}/shots", exist_ok=True)
for i, q in enumerate(sel, 1):
    html = g.card_html(q, i)
    name = q["id"].replace("A-G1-M-T1-", "b")
    open(f"{OUT}/cards/{name}.html", "w").write(html)
    subprocess.run(["google-chrome", "--headless", "--disable-gpu", "--no-sandbox",
                    f"--screenshot={OUT}/shots/{name}.png", "--window-size=720,1000",
                    f"{OUT}/cards/{name}.html"], capture_output=True)
print(json.dumps({"rendered": len(sel), "first": sel[0]["id"] if sel else None,
                  "last": sel[-1]["id"] if sel else None}, ensure_ascii=False))
