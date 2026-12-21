"""يبني ملف لزق أسئلة صح/خطأ من بنك اللعبة القديمة بأرقام جديدة.

المدخلات: /tmp/rows3.jsonl (دروس البنك الجديد: grade/subject/term/unit/lesson/prompt/explanation)
و/tmp/old_bank.json (أسئلة اللعبة القديمة بعد استخراجها من ملف الـHTML).
المخرج: /downloads/sql_paste/true_false_questions.txt — SQL بس، أرقام جديدة G<صف>T<ترم>-<مادة>-TF-<رقم>.
كل سؤال لازم يتحدد درسه بثقة ≥ 0.4 وإلا يتساب للمراجعة اليدوية.
"""
STOP=set('في من على عن الى إلى هو هي ما لا أن أن التي الذي هذا هذه مع كان كانت كل بعض بين عند ثم أو او و ال'.split())
def toks(t):
    t=re.sub(r'[\u064B-\u0652]','',t or '')
    t=re.sub(r'[^\u0621-\u064Aa-zA-Z0-9 ]',' ',t)
    return [w.strip().lower() for w in t.split() if len(w.strip())>=3 and w.strip().lower() not in STOP]
SUBJ={'AR':'arabic','EN':'english','MA':'math','MATH':'math','RE':'islamic_religion','SC':'science','SS':'social_studies','ICT':'ict'}
lesson_docs=collections.defaultdict(dict)
for r in rows:
    k=(r['grade'],r['subject_id'],r['term'])
    d=lesson_docs[k].setdefault((r['unit'],r['lesson']), collections.Counter())
    for w in toks(r['prompt'])+toks(r['explanation']): d[w]+=1
old=json.load(open('/tmp/old_bank.json'))
tf=[r for r in old if r[2]=='tf']
def parse(qid):
    m=re.match(r'G(\d)T(\d)-([A-Z]+)', qid)
    if not m: return None
    sub=SUBJ.get(m.group(3))
    return (int(m.group(1)), sub, int(m.group(2))) if sub else None
def esc(s):
    return "'" + str(s).replace("'","''") + "'"
out=[]; skipped=[]; seq=collections.Counter()
for q in tf:
    qid=q[0]; prompt=q[3]; diff=q[4]; ans=q[6]; expl=q[8] if len(q)>8 and isinstance(q[8],str) else ''
    k=parse(qid)
    if not k or k not in lesson_docs: skipped.append(qid); continue
    qt=set(toks(prompt)+toks(expl)); best=None; bs=0.0
    for key,cnt in lesson_docs[k].items():
        if not qt: continue
        s=sum(1 for w in qt if w in cnt)/len(qt)
        if s>bs: bs=s; best=key
    if not best or bs<0.4: skipped.append(qid); continue
    if ans not in ('صح','خطأ'): skipped.append(qid); continue
    g,sub,term=k
    code=re.match(r'G\dT\d-([A-Z]+)',qid).group(1)
    seq[(g,term,code)]+=1
    newid=f'G{g}T{term}-{code}-TF-{seq[(g,term,code)]:03d}'
    d=diff if diff in (1,2,3) else 1
    lang='en' if sub=='english' else 'ar'
    out.append(
      "insert into v2.questions (id, pack_id, subject_id, grade, term, unit, lesson, difficulty, prompt, options, correct_index, explanation, kind, accepted_answers, lang)\n"
      f"values ({esc(newid)}, (select id from v2.content_packs where is_active limit 1), {esc(sub)}, {g}, {term}, {esc(best[0])}, {esc(best[1])}, {d}, {esc(prompt)}, '[\"صح\", \"خطأ\"]'::jsonb, {0 if ans=='صح' else 1}, {esc(expl)}, 'true_false', '[]'::jsonb, {esc(lang)})\n"
      "on conflict (id) do nothing;\n")
open('/downloads/sql_paste/true_false_questions.txt','w').write('\n'.join(out))
print('written', len(out), 'skipped', len(skipped))
print('by grade/term:', collections.Counter((k[0]) for k in seq for _ in range(seq[k])).most_common())
