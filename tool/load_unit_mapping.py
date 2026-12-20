# Writes the unit and lesson of each placed question into v2, through the API.
#
#   python3 tool/load_unit_mapping.py /tmp/unit_mapping.json
#
# One PATCH per group of questions that share a unit and a lesson, so 9,838
# questions cost a few hundred requests instead of 9,838. Only the questions the
# mapping placed are touched: an unplaced question keeps what it had.

import glob
import json
import sys
import urllib.error
import urllib.request
from _key import service_key

BASE = 'https://igsypezujfzumipfncmy.supabase.co'
KEY = service_key()
H = {'apikey': KEY, 'Authorization': 'Bearer ' + KEY, 'Accept-Profile': 'v2',
     'Content-Profile': 'v2', 'Content-Type': 'application/json'}


def call(method, path, body=None, prefer=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=dict(H))
    if prefer:
        req.add_header('Prefer', prefer)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return r.status, r.read()[:200]
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def main():
    mapping = json.load(open(sys.argv[1] if len(sys.argv) > 1 else '/tmp/unit_mapping.json'))
    groups = {}
    for qid, m in mapping.items():
        groups.setdefault((m['unit'], m['lesson']), []).append(qid)

    sent = 0
    failed = 0
    for (unit, lesson), ids in groups.items():
        for i in range(0, len(ids), 100):
            chunk = ids[i:i + 100]
            path = '/rest/v1/questions?id=in.(' + ','.join(chunk) + ')'
            status, body = call('PATCH', path, {'unit': unit, 'lesson': lesson},
                                prefer='return=minimal')
            if status >= 300:
                failed += 1
                if failed <= 3:
                    print('FAILED', status, body)
            else:
                sent += len(chunk)
        if sent % 2000 < 40:
            print('  updated', sent)
    print('updated rows:', sent, 'failed batches:', failed)

    def count(query):
        req = urllib.request.Request(BASE + '/rest/v1/questions?select=id&' + query + '&limit=1',
                                     headers=dict(H, **{'Prefer': 'count=exact'}))
        with urllib.request.urlopen(req, timeout=60) as r:
            cr = r.headers.get('Content-Range', '')
            return int(cr.split('/')[-1]) if '/' in cr else -1

    print()
    print('read back from the server:')
    print('  term-one rows           :', count('term=eq.1'))
    print('  with a real unit        :', count('term=eq.1&unit=neq.'))
    print('  with a real lesson      :', count('term=eq.1&lesson=neq.'))
    print('  with both               :', count('term=eq.1&unit=neq.&lesson=neq.'))
    for grade in range(1, 7):
        print(f'  grade {grade}: unit {count(f"term=eq.1&grade=eq.{grade}&unit=neq.")}, '
              f'lesson {count(f"term=eq.1&grade=eq.{grade}&lesson=neq.")}, '
              f'neither {count(f"term=eq.1&grade=eq.{grade}&unit=eq.&lesson=eq.")}')


if __name__ == '__main__':
    main()