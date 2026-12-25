import json, urllib.request, urllib.error, re

KEY = open('/home/sandbox/.vault/supabase-service-role-the-tutor-f66c7e/password').read().strip()
BASE = 'https://igsypezujfzumipfncmy.supabase.co/rest/v1'
H = {'apikey': KEY, 'Authorization': 'Bearer ' + KEY, 'Accept-Profile': 'v2',
     'Content-Profile': 'v2', 'Content-Type': 'application/json', 'Prefer': 'return=minimal'}
PACK = 'f0dc6296-2320-465d-bdc4-458a4f42dd57'
AR = '٠١٢٣٤٥٦٧٨٩'


def to_ar(s):
    return ''.join(AR[int(c)] if c.isdigit() else c for c in s)


def arith(r):
    return bool(re.fullmatch(r'[\d\s\+\-−=]+', r or ''))


bank = json.load(open('/downloads/exam_night/docs/rebuild/g1_math_t2/bank.json'))
rules = {}
for line in open('/downloads/exam_night/docs/rebuild/g1_math_t2/audit.jsonl'):
    d = json.loads(line)
    rules[d['id']] = d.get('answer_rule', '')
st = json.load(open('/downloads/exam_night/docs/rebuild/g1_math_t2/structure.json'))
chap = {c: (u['unit'] + ': ' + u['title']) for u in st['units'] for c in u['concepts']}
DIFF = {'easy': 1, 'medium': 2, 'hard': 3}

SENT = {
    'تمييز الأشكال المجسمة': ('الشكل المجسم المطابق للجسم في السؤال.', 'The solid shape that matches the object.'),
    'تكوين أشكال من مجموعة أشكال': ('نجمع عدد الأشكال في المجموعة.', 'Add the number of shapes in the set.'),
    'مقارنة السعة (أكثر/أقل)': ('نقارن كمية الماء في الوعاءين.', 'Compare the water in the two jars.'),
    'ترتيب الأوعية حسب الكمية': ('نرتب الكميات من الأصغر إلى الأكبر.', 'Order the amounts from least to most.'),
    'الجمع حتى ٢٠ بتكوين ١٠': ('نكوّن ١٠ أولًا ثم نضيف الباقي.', 'Make ten first, then add the rest.'),
    'جمع ثلاثة أعداد حتى ٢٠': ('نجمع عددين ثم نضيف الثالث.', 'Add two numbers, then add the third.'),
    'الطرح حتى ٢٠ باستخدام ١٠': ('نأخذ من العدد الأول.', 'Take away from the first number.'),
    'تكوين العشرات': ('العددان معًا يساويان ١٠.', 'The two numbers make 10.'),
    'الآحاد والعشرات': ('العشرات أولًا والباقي آحاد.', 'Tens first, the rest are ones.'),
    'المئات': ('كل ١٠٠ تساوي ١٠ عشرات.', 'Each 100 is 10 tens.'),
    'تكوين أشكال من أشكال صغيرة': ('نعدّ الأشكال في الرسم.', 'Count the shapes in the picture.'),
    'الساعة الكاملة': ('عقرب الساعة على الساعة وعقرب الدقايق على ١٢.', 'The hour hand is on the hour and the minute hand on 12.'),
    'الساعة والنصف': ('عقرب الدقايق على ٦ يعني نصف ساعة.', 'The minute hand on 6 means half past.'),
    'مسائل كلامية بالجمع والطرح': ('نحدد العملية ثم نحسب.', 'Pick the operation, then work it out.'),
    'الترتيب والموقع في المسائل': ('عدد من أمامه + من خلفه.', 'The people in front plus the people behind.'),
}

rows = []
for q in bank:
    opts = q['options']
    ci = opts.index(q['answer'])
    rule = rules.get(q['id'], '')
    is_ar = q['lang'] == 'ar'
    f = (to_ar(rule) if is_ar else rule) if arith(rule) else None
    sent = SENT[q['concept']][0 if is_ar else 1]
    expl = (f + '. ' + sent) if f else sent
    rows.append({'id': q['id'], 'pack_id': PACK, 'subject_id': 'math', 'grade': 1, 'term': 2,
                 'unit': chap[q['concept']], 'lesson': q['concept'], 'difficulty': DIFF[q['difficulty']],
                 'prompt': q['stem'], 'options': opts, 'correct_index': ci, 'explanation': expl,
                 'image_path': ('assets/questions/%s.png' % q['id'].lower()) if q['visual'] else None,
                 'kind': 'choice', 'accepted_answers': [], 'accepted_indices': [],
                 'lang': q['lang'], 'source_kind': 'authored', 'source_book': None, 'source_page': None})


def call(method, path, body=None):
    data = json.dumps(body, ensure_ascii=False).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method)
    for k, v in H.items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return (e.code, e.read().decode()[:300])


print('rows', len(rows), 'with image', sum(1 for r in rows if r['image_path']))
print('insert ->', call('POST', '/questions', rows))
json.dump(rows, open('/workspace/v100/v100_t2_rows.json', 'w'), ensure_ascii=False)
