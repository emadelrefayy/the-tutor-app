"""تفعيل v100: v99 يفضل زي ما هو لحد آخر لحظة، وبعدين نقل الصفوف + التبديل."""
import json, urllib.request, urllib.error

KEY=open('/home/sandbox/.vault/supabase-service-role-the-tutor-f66c7e/password').read().strip()
BASE='https://igsypezujfzumipfncmy.supabase.co/rest/v1'
H={'apikey':KEY,'Authorization':'Bearer '+KEY,'Accept-Profile':'v2','Content-Profile':'v2',
   'Content-Type':'application/json','Prefer':'return=minimal'}
V99='8f4a18fe-b6ef-4ba0-acc5-21e7ed57278c'
V100=json.load(open('/workspace/v100/v100_built.json'))['pack_id']

def call(method, path, body=None):
    data=json.dumps(body, ensure_ascii=False).encode() if body is not None else None
    req=urllib.request.Request(BASE+path, data=data, method=method)
    for k,v in H.items(): req.add_header(k,v)
    try:
        with urllib.request.urlopen(req, timeout=180) as r:
            raw=r.read().decode(); return r.status, (json.loads(raw) if raw.strip() else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:400]

def count(pack):
    req=urllib.request.Request(f'{BASE}/questions?select=id&pack_id=eq.{pack}')
    for k in ('apikey','Authorization','Accept-Profile'):
        req.add_header(k, H[k])
    req.add_header('Prefer','count=exact'); req.add_header('Range','0-0')
    with urllib.request.urlopen(req, timeout=60) as r:
        return int(r.headers['content-range'].split('/')[1])

if __name__=='__main__':
    print('before: v99', count(V99), 'v100', count(V100))
    print('1 deactivate v99 ->', call('PATCH', '/content_packs?version=eq.99', {'is_active': False}))
    print('2 move rows      ->', call('PATCH', f'/questions?pack_id=eq.{V99}', {'pack_id': V100}))
    print('3 activate v100  ->', call('PATCH', f'/content_packs?id=eq.{V100}', {'is_active': True}))
    print('after: v99', count(V99), 'v100', count(V100))
