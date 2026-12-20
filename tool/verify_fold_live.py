# Asks the live server the only question that matters about the fold: would it
# accept the plain spelling of a real answer? It does it the way a child does,
# through the public API, with a real student token.
#
#   python3 tool/verify_fold_live.py <name> <number> <pin>
#
# It submits one answer per fold rule and prints what the server said, then the
# same question with a wrong answer, which must come back false. Nothing is
# deleted here: the rows belong to a student, and the student rules say retire,
# never delete, so the cleanup is done by whoever has the database.

import json
import sys
import urllib.error
import urllib.request

BASE = 'https://igsypezujfzumipfncmy.supabase.co'
PUBLISHABLE = 'sb_publishable_OTYkL8ZByokGwjzF1XUS7g_QTtWEEcv'
H = {'apikey': PUBLISHABLE, 'Authorization': 'Bearer ' + PUBLISHABLE,
     'Content-Profile': 'v2', 'Accept-Profile': 'v2',
     'Content-Type': 'application/json'}

# One question per rule, with the accepted answer the bank holds and the plain
# spelling a child would type.
CASES = [
    ('G1T1-AR-035', 'كره', 'taa marbuta', 'كرة'),
    ('G5T1-AR-188', 'اقصي', 'alef maqsura', 'أقصى'),
    ('G2T1-MATH-363', '١٠٥', 'arabic digits', '105'),
    ('G1T1-AR-045', 'اصحابي', 'alef form', 'أصحابي'),
    ('G5T1-RE-541', '١٦٠٠', 'arabic digits, four', '1600'),
]
REFUSAL = ('G1T1-AR-045', 'أعدائي', 'must be refused')


def call(path, body):
    req = urllib.request.Request(BASE + path, data=json.dumps(body).encode(),
                                 method='POST', headers=H)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def main():
    if len(sys.argv) < 4:
        print('usage: verify_fold_live.py <name> <number> <pin>')
        return 1
    name, number, pin = sys.argv[1:4]

    status, login = call('/rest/v1/rpc/student_login', {
        'p_name': name, 'p_number': number, 'p_pin': pin,
    })
    token = login.get('token') if isinstance(login, dict) else None
    if not token:
        print('login failed:', status, login)
        return 1
    print('signed in as', login.get('display_name'), 'grade', login.get('grade'))
    print()

    for question_id, typed, rule, book in CASES:
        status, res = call('/rest/v1/rpc/submit_written_attempt', {
            'p_token': token, 'p_question_id': question_id, 'p_answer': typed,
        })
        correct = res.get('correct') if isinstance(res, dict) else None
        print(f'{rule:<22} {question_id:<16} typed {typed!r} for {book!r} '
              f'-> correct={correct} points={res.get("points") if isinstance(res, dict) else "?"} '
              f'(HTTP {status})')

    question_id, typed, rule = REFUSAL
    status, res = call('/rest/v1/rpc/submit_written_attempt', {
        'p_token': token, 'p_question_id': question_id, 'p_answer': typed,
    })
    correct = res.get('correct') if isinstance(res, dict) else None
    print(f'{rule:<22} {question_id:<16} typed {typed!r} '
          f'-> correct={correct} (HTTP {status})')
    return 0


if __name__ == '__main__':
    sys.exit(main())
