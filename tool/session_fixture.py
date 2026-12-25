#!/usr/bin/env python3
"""يولّد test/fixtures/session_payloads.json من ردود حقيقية.

بيشغّل السيشن على Postgres محلي (dbname=sess_test) بنفس الدوال اللي في
supabase/migrations، وبيسجّل الردود زي ما رجعت بالحرف. الاختبارات في Dart
بتقرا الملف ده، فلو شكل الرد اتغيّر في السيرفر الاختبار بيقع.

التايمر هنا حقيقي: بنستنى نافذة كل سؤال فعلًا (١٨ ثانية لسيشن ١٠ أسئلة).
"""
import json
import subprocess
import sys
import time

DSN = "host=127.0.0.1 port=55432 user=postgres dbname=sess_test"
HOST_TOKEN = "tok-salem"
PLAYER_TOKEN = "tok-maryam"
HOST_ID = "11111111-1111-1111-1111-111111111111"
PLAYER_ID = "22222222-2222-2222-2222-222222222222"


def sql(q, quiet=False):
    """ينفّذ استعلام ويرجّع الناتج كنص (أو dict لو JSON)."""
    r = subprocess.run(["psql", DSN, "-tA", "-v", "ON_ERROR_STOP=1", "-c", q],
                       capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(f"فشل الاستعلام:\n{q}\n{r.stderr}")
    out = r.stdout.strip()
    if not quiet and out.startswith("{"):
        return json.loads(out)
    return out


def rpc(fn, *args):
    """بينادي دالة v2 بوسائط نصية."""
    parts = []
    for a in args:
        if isinstance(a, int):
            parts.append(str(a))
        elif a is None:
            parts.append("null")
        else:
            parts.append("'" + str(a).replace("'", "''") + "'")
    return sql(f"select v2.{fn}({', '.join(parts)})::text")


def main():
    # ---- تجهيز: طلبة وتوكنات ونضافة من تشغيل قديم ----
    sql(f"delete from v2.session_answers where student_id in ('{HOST_ID}','{PLAYER_ID}')", quiet=True)
    sql(f"delete from v2.session_players where student_id in ('{HOST_ID}','{PLAYER_ID}')", quiet=True)
    sql("delete from v2.session_points", quiet=True)
    sql("delete from v2.quiz_sessions", quiet=True)
    sql(f"delete from v2.login_sessions where student_id in ('{HOST_ID}','{PLAYER_ID}')", quiet=True)
    for tok, sid in ((HOST_TOKEN, HOST_ID), (PLAYER_TOKEN, PLAYER_ID)):
        sql("insert into v2.login_sessions (token_hash, student_id, expires_at) "
            f"values (md5('{tok}'), '{sid}', now() + interval '1 day')", quiet=True)

    p = {}

    # ---- إنشاء وانضمام وغرفة الانتظار ----
    created = rpc("session_create", HOST_TOKEN, "science", 10, None)
    p["create"] = created
    code = created["code"]
    p["join"] = rpc("session_join", PLAYER_TOKEN, code)
    p["lobby"] = rpc("session_lobby", HOST_TOKEN, code)

    # ---- البدء: عدّاد ٣ ثواني ----
    p["start"] = rpc("session_start", HOST_TOKEN, code)
    p["state_countdown"] = rpc("session_state", PLAYER_TOKEN, code)

    window = p["start"]["per_question_seconds"]
    time.sleep(3.6)  # العدّاد خلص، إحنا في السؤال الأول

    p["state_running"] = rpc("session_state", PLAYER_TOKEN, code)
    # إجابة صح على السؤال الحالي: ١٠ + سرعة
    p["answer_0"] = rpc("session_answer", PLAYER_TOKEN, code, 1, 0)
    p["answer_again"] = rpc("session_answer", PLAYER_TOKEN, code, 1, 0)
    p["answer_not_current"] = rpc("session_answer", PLAYER_TOKEN, code, 5, 0)

    # ---- السؤال التاني والتالت: بنستنى النافذة الحقيقية ----
    time.sleep(window + 0.8)
    p["state_next_question"] = rpc("session_state", PLAYER_TOKEN, code)
    p["answer_1"] = rpc("session_answer", PLAYER_TOKEN, code, 2, 0)
    time.sleep(window + 0.8)
    p["answer_2"] = rpc("session_answer", PLAYER_TOKEN, code, 3, 0)
    p["state_after"] = rpc("session_state", PLAYER_TOKEN, code)

    # ---- الترتيب والرصيد ----
    p["finish"] = rpc("session_finish", HOST_TOKEN, code)
    p["points"] = rpc("session_points_balance", PLAYER_TOKEN)

    # ---- ريماتش بنفس الأسئلة ----
    rematch = rpc("session_create", HOST_TOKEN, "science", 10, created["session_id"])
    p["rematch"] = rematch
    p["rematch_state"] = rpc("session_state", HOST_TOKEN, rematch["code"])

    with open("test/fixtures/session_payloads.json", "w") as f:
        json.dump(p, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")

    print(json.dumps({
        "code": code,
        "window": window,
        "countdown": p["start"]["countdown_seconds"],
        "position_after_countdown": p["state_running"]["current_position"],
        "answer_0": p["answer_0"],
        "answer_again": p["answer_again"].get("error"),
        "answer_not_current": p["answer_not_current"].get("error"),
        "position_next": p["state_next_question"]["current_position"],
        "answers": [a["position"] for a in p["state_after"]["answers"]],
        "score": p["state_after"]["my_score"],
        "standings": p["finish"]["standings"],
        "points": p["points"],
    }, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
