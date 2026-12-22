# -*- coding: utf-8 -*-
"""
تنزيل كل أسئلة v2.questions من الداتابيز إلى كاش محلي.
بيستخدمه rebuild_index.py كعمود أساسي للفهرس.
الاستخدام: python3 fetch_questions.py
"""
import json, subprocess, os, sys

KEY = open(os.path.expanduser('~/.vault/supabase-service-role-the-tutor-f66c7e/password')).read().strip()
URL = "https://igsypezujfzumipfncmy.supabase.co/rest/v1/questions"
SEL = "id,subject_id,grade,term,lang,unit,lesson,kind,difficulty"
OUT = '/workspace/analysis/questions_all.json'


def fetch():
    rows, start = [], 0
    while True:
        cmd = ["curl", "-s", "-H", f"apikey: {KEY}", "-H", f"Authorization: Bearer {KEY}",
               "-H", "Accept-Profile: v2", "-H", f"Range: {start}-{start+999}",
               f"{URL}?select={SEL}&order=id.asc"]
        batch = json.loads(subprocess.run(cmd, capture_output=True, text=True).stdout)
        if not batch:
            break
        rows.extend(batch)
        start += 1000
        if len(batch) < 1000:
            break
    return rows


if __name__ == '__main__':
    rows = fetch()
    json.dump(rows, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False)
    print("fetched", len(rows), "->", OUT)
