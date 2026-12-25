import json, collections

BANK='/downloads/exam_night/docs/rebuild/g1_math_t1/bank.json'
STRUCT='/downloads/exam_night/docs/rebuild/g1_math_t1/structure.json'
AUDIT='/downloads/exam_night/docs/rebuild/g1_math_t1/audit.jsonl'
bank=json.load(open(BANK)); st=json.load(open(STRUCT))
chap={c:(u['unit']+': '+u['title']) for u in st['units'] for c in u['concepts']}
rules={}
for line in open(AUDIT):
    d=json.loads(line); rules[d['id']]=d.get('answer_rule','')
DIFF={'easy':1,'medium':2,'hard':3}
rows=[]
for q in bank:
    opts=q['options']
    if q['answer'] not in opts: raise SystemExit('answer not in options: '+q['id'])
    rows.append({
        'id': q['id'], 'pack_id': None, 'subject_id': 'math', 'grade': 1, 'term': 1,
        'unit': chap[q['concept']], 'lesson': q['concept'], 'difficulty': DIFF[q['difficulty']],
        'prompt': q['stem'], 'options': opts, 'correct_index': opts.index(q['answer']),
        'explanation': rules.get(q['id'],''),
        'image_path': ('assets/questions/%s.png' % q['id'].lower()) if str(q.get('visual','')).strip() else None,
        'kind': 'choice', 'accepted_answers': [], 'accepted_indices': [],
        'lang': q['lang'], 'source_kind': 'authored', 'source_book': None, 'source_page': None,
    })
json.dump(rows, open('/workspace/v100/v100_new_rows.json','w'), ensure_ascii=False)
print('rows', len(rows))
print('with image', sum(1 for r in rows if r['image_path']))
print('langs', collections.Counter(r['lang'] for r in rows))
print('units', len({r['unit'] for r in rows}), 'concepts', len({r['lesson'] for r in rows}))
print('difficulty', collections.Counter(r['difficulty'] for r in rows))
print('no explanation', sum(1 for r in rows if not r['explanation']))
print('sample:', json.dumps(rows[0], ensure_ascii=False)[:350])
