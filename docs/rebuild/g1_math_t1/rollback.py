"""رجوع: v99 يبقى النشط وصفوفه ترجع له. الأسئلة الـ٩٦ تفضل في v100 غير نشطة."""
import json, urllib.request, urllib.error

KEY=open('/home/sandbox/.vault/supabase-service-role-the-tutor-f66c7e/password').read().strip()
BASE='https://igsypezujfzumipfncmy.supabase.co/rest/v1'
H={'apikey':KEY,'Authorization':'Bearer '+KEY,'Accept-Profile':'v2','Content-Profile':'v2',
   'Content-Type':'application/json','Prefer':'return=minimal'}
V99='8f4a18fe-b6ef-4ba0-acc5-21e7ed57278c'
V100=json.load(open('/workspace/v100/v100_built.json'))['pack_id']

def call(method, path, body=None):
    data=json.dumps(body).encode() if body is not None else None
    req=urllib.request.Request(BASE+path, data=data, method=method)
    for k,v in H.items(): req.add_header(k,v)
    try:
        with urllib.request.urlopen(req, timeout=180) as r: return r.status
    except urllib.error.HTTPError as e: return (e.code, e.read().decode()[:300])

if __name__=='__main__':
    print('1 deactivate v100 ->', call('PATCH', f'/content_packs?id=eq.{V100}', {'is_active': False}))
    print('2 move rows back  ->', call('PATCH', f'/questions?pack_id=eq.{V100}&id=not.like.A-G1-M-T1-*&id=not.like.B-G1-M-T2-*', {'pack_id': V99}))
    print('3 activate v99    ->', call('PATCH', '/content_packs?version=eq.99', {'is_active': True}))
