#!/usr/bin/env python3
"""اختبار حقيقي للسيشن المتزامن على مشروع Supabase بتاع اللعبة.

بيعمل طالبين تجريبيين (is_test = true، أرقام ٩٩٩١/٩٩٩٢) وسيشن بكود، ويلعبها
فعلًا على السيرفر: عدّاد → إجابة قبل العدّاد → السؤال الأول → تكرار →
سؤال مش في وقته → الإجابة الصح → الانتقال لوحده للسؤال الجاي.

في الآخر بيقفل السيشن وبيقاعد الطالبين التجريبيين (retire).

ملاحظة: service_role عنده INSERT/SELECT بس على جداول السيشن، مفيش DELETE
ولا UPDATE، فصفوف السيشن نفسها بتفضل في الداتابيز (مقفولة ومش بتأثر على حد).
"""
import hashlib
import json
import sys
import time
import urllib.error
import urllib.request

URL = "https://igsypezujfzumipfncmy.supabase.co"
SK = open("/home/sandbox/.vault/supabase-service-role-the-tutor-f66c7e/password").read().strip()

HOST_TOKEN = "sess-test-host-2512"
PLAYER_TOKEN = "sess-test-player-2512"
HOST_NO = 9991
PLAYER_NO = 9992


def call(method, path, body=None, prefer=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(URL + path, data=data, method=method)
    req.add_header("apikey", SK)
    req.add_header("Authorization", "Bearer " + SK)
    req.add_header("Content-Type", "application/json")
    req.add_header("Accept-Profile", "v2")
    req.add_header("Content-Profile", "v2")
    if prefer:
        req.add_header("Prefer", prefer)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw.strip() else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()


def rpc(fn, args):
    return call("POST", f"/rest/v1/rpc/{fn}", args)


def show(label, status, out):
    print(f"{label}: [{status}] {json.dumps(out, ensure_ascii=False)}")


def main():
    # ---- ١) الطالبين التجريبيين (لو مش موجودين) + توكناتهم ----
    ids = {}
    for no, name in ((HOST_NO, "تجربة سيشن أ"), (PLAYER_NO, "تجربة سيشن ب")):
        st, rows = call("GET", f"/rest/v1/students?select=id&student_no=eq.{no}")
        if st == 200 and rows:
            ids[no] = rows[0]["id"]
        else:
            st, out = call("POST", "/rest/v1/students",
                           {"display_name": name, "grade": 4,
                            "student_no": no, "is_test": True},
                           prefer="return=representation")
            if st not in (200, 201):
                print("فشل إنشاء طالب:", st, out)
                return 1
            ids[no] = out[0]["id"]

    for no, token in ((HOST_NO, HOST_TOKEN), (PLAYER_NO, PLAYER_TOKEN)):
        # السيرفر بيخزّن sha256 للتوكن (اتأكد بالتجربة: md5 مش بيمشي).
        h = hashlib.sha256(token.encode()).hexdigest()
        call("POST", "/rest/v1/login_sessions",
             {"token_hash": h, "student_id": ids[no],
              "expires_at": time.strftime("%Y-%m-%dT%H:%M:%S+00:00",
                                          time.gmtime(time.time() + 86400))},
             prefer="return=minimal")
    print("١) الطالبين التجريبيين والتوكنات: تمام")

    # ---- ٢) إنشاء السيشن والانضمام ----
    st, created = rpc("session_create", {"p_token": HOST_TOKEN, "p_subject": None,
                                         "p_count": 10, "p_source": None})
    show("٢) session_create", st, created)
    if st != 200 or not isinstance(created, dict) or "code" not in created:
        return 1
    code = created["code"]
    st, joined = rpc("session_join", {"p_token": PLAYER_TOKEN, "p_code": code})
    show("   session_join", st, joined)

    # ---- ٣) البدء والعدّاد ----
    st, started = rpc("session_start", {"p_token": HOST_TOKEN, "p_code": code})
    show("٣) session_start", st, started)

    st, state0 = rpc("session_state", {"p_token": PLAYER_TOKEN, "p_code": code})
    print("   قبل العدّاد: current_position =", state0.get("current_position"),
          "· countdown =", state0.get("countdown_seconds"),
          "· per_question =", state0.get("per_question_seconds"))

    st, early = rpc("session_answer", {"p_token": PLAYER_TOKEN, "p_code": code,
                                       "p_position": 1, "p_chosen": 0})
    show("   إجابة قبل العدّاد", st, early)

    # ---- ٤) بعد العدّاد: السؤال الأول ----
    time.sleep(3.6)
    st, state1 = rpc("session_state", {"p_token": PLAYER_TOKEN, "p_code": code})
    print("٤) بعد العدّاد: current_position =", state1.get("current_position"),
          "· الباقي من السؤال =", state1.get("seconds_left_in_question"))

    st, wrong_slot = rpc("session_answer", {"p_token": PLAYER_TOKEN, "p_code": code,
                                            "p_position": 5, "p_chosen": 0})
    show("   إجابة على سؤال ٥ وإحنا في ١", st, wrong_slot)

    q1 = state1["questions"][0]
    st, truth = call("GET", f"/rest/v1/questions?select=correct_index&id=eq.{q1['id']}")
    correct = truth[0]["correct_index"] if st == 200 and truth else 0

    st, ans1 = rpc("session_answer", {"p_token": PLAYER_TOKEN, "p_code": code,
                                      "p_position": 1, "p_chosen": correct})
    show("   إجابة صح على السؤال ١", st, ans1)

    st, again = rpc("session_answer", {"p_token": PLAYER_TOKEN, "p_code": code,
                                       "p_position": 1, "p_chosen": correct})
    show("   نفس السؤال تاني", st, again)

    # ---- ٥) الانتقال لوحده للسؤال اللي بعده ----
    wait = min((state1.get("seconds_left_in_question") or 0) + 1.5, 25)
    time.sleep(max(0, wait))
    st, state2 = rpc("session_state", {"p_token": PLAYER_TOKEN, "p_code": code})
    print("٥) بعد نافذة السؤال: current_position =", state2.get("current_position"),
          "· نقطي =", state2.get("my_score"))

    nxt = [q for q in state2["questions"] if q["position"] == state2["current_position"]][0]
    st, truth2 = call("GET", f"/rest/v1/questions?select=correct_index&id=eq.{nxt['id']}")
    correct2 = truth2[0]["correct_index"] if st == 200 and truth2 else 0
    st, ans2 = rpc("session_answer", {"p_token": PLAYER_TOKEN, "p_code": code,
                                      "p_position": state2["current_position"],
                                      "p_chosen": correct2})
    show("   إجابة السؤال الجاي", st, ans2)

    # ---- ٦) نقفل السيشن ونقاعد الطالبين ----
    st, fin = rpc("session_finish", {"p_token": HOST_TOKEN, "p_code": code})
    print("٦) session_finish:", st, "· الترتيب:", json.dumps(fin.get("standings")
          if isinstance(fin, dict) else fin, ensure_ascii=False))
    for no in (HOST_NO, PLAYER_NO):
        st, _ = call("PATCH", f"/rest/v1/students?id=eq.{ids[no]}",
                     {"retired_at": time.strftime("%Y-%m-%dT%H:%M:%S+00:00",
                                                  time.gmtime())})
        print(f"   تقاعد الطالب التجريبي {no}: [{st}]")
    print("الكود التجريبي:", code)
    return 0


if __name__ == "__main__":
    sys.exit(main())
