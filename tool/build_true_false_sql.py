"""يبني ملف لزق أسئلة صح/خطأ من بنك اللعبة القديمة، بأرقام جديدة.

    python3 tool/build_true_false_sql.py

المدخلات (بتتجمّع في /tmp من السيرفر وملف اللعبة القديمة):
  /tmp/rows3.jsonl  دروس البنك الجديد: grade/subject/term/unit/lesson/prompt/explanation
  /tmp/old_bank.json أسئلة اللعبة القديمة بعد استخراجها من ملف الـHTML

المخرج: /downloads/sql_paste/true_false_questions.txt — SQL بس، وأرقام جديدة
بصيغة G<صف>T<ترم>-<مادة>-TF-<رقم> عشان مفيش تعارض مع أرقام قديمة.

قاعدة الربط: كل سؤال لازم يتحدد درسه بمطابقة نص السؤال والشرح مع دروس البنك
الجديد بثقة ≥ 0.4، وإلا يتساب للمراجعة اليدوية.

الفلتر الدائم (reject_reason): السؤال مايخرجش من هنا غير وهو نضيف — بديلين
مش ["صح","خطأ"]، أو بادئة كتاب/مرجع صفحة جوه النص، أو شرح مش بيقول ليه صح
أو ليه خطأ، أو بديلين متطابقين بعد التطبيع (الطالب بيدوس التوأم فيتحسب غلط
وهو صح).
"""
import collections
import json
import re
import unicodedata

STOP = set(
    'في من على عن الى إلى هو هي ما لا أن أن التي الذي هذا هذه مع كان كانت '
    'كل بعض بين عند ثم أو او و ال'.split()
)
SUBJECT_BY_CODE = {
    'AR': 'arabic',
    'EN': 'english',
    'MA': 'math',
    'MATH': 'math',
    'RE': 'islamic_religion',
    'SC': 'science',
    'SS': 'social_studies',
    'ICT': 'ict',
}
_TRUE_WORDS = {'صح', 'صحيحة', 'صحيح'}
_FALSE_WORDS = {'خطأ', 'خطأ.', 'خاطئة', 'غير صحيحة'}
_PREFIXES = [
    r'^\s*نشاط\s*\d+\s*[:：]\s*',
    r'^\s*السؤال\s*\S+\s*[:：]\s*',
    r'^\s*حدد\s+(مدى\s+)?صحة\s+أو\s+خطأ\s+العبارة\s+الآتية\s*[:：]\s*',
    r'^\s*حدد\s+مدى\s+صحة\s+العبارة\s+التالية\s*[:：]\s*',
    r'^\s*ضع\s+علامة.*?[:：]\s*',
]
_PAGE_REF = re.compile(r'\s*ص\s*\d+\s*')


def tokens(text):
    text = re.sub(r'[\u064B-\u0652]', '', text or '')
    text = re.sub(r'[^\u0621-\u064Aa-zA-Z0-9 ]', ' ', text)
    return [
        word.strip().lower()
        for word in text.split()
        if len(word.strip()) >= 3 and word.strip().lower() not in STOP
    ]


def fold(text):
    """تطبيع الحروف زي السيرفر، عشان المقارنة تبقى زي التطبيق."""
    out = unicodedata.normalize('NFKC', str(text or ''))
    out = re.sub(r'[\u064B-\u0652\u0670\u0640]', '', out)
    for a, b in (('أ', 'ا'), ('إ', 'ا'), ('آ', 'ا'), ('ٱ', 'ا'),
                 ('ة', 'ه'), ('ى', 'ي'), ('ؤ', 'و'), ('ئ', 'ي'), ('ء', '')):
        out = out.replace(a, b)
    return re.sub(r'\s+', ' ', out).strip()


def reject_reason(row):
    """سبب رفض السؤال، أو None لو نضيف."""
    options = row.get('options') or []
    if [fold(option) for option in options] != ['صح', 'خطا']:
        return 'options'
    prompt = row.get('prompt') or ''
    if any(re.search(pattern, prompt) for pattern in _PREFIXES):
        return 'book_prefix'
    if _PAGE_REF.search(prompt):
        return 'page_ref'
    explanation = (row.get('explanation') or '').strip()
    if len(explanation) < 10:
        return 'no_explanation'
    if len({fold(option) for option in options}) < len(options):
        return 'duplicate_options'
    return None


def parse_id(question_id):
    match = re.match(r'G(\d)T(\d)-([A-Z]+)', question_id)
    if not match:
        return None
    subject = SUBJECT_BY_CODE.get(match.group(3))
    if not subject:
        return None
    return int(match.group(1)), subject, int(match.group(2))


def escape(value):
    return "'" + str(value).replace("'", "''") + "'"


def main():
    rows = [json.loads(line) for line in open('/tmp/rows3.jsonl')]
    lesson_docs = collections.defaultdict(dict)
    for row in rows:
        key = (row['grade'], row['subject_id'], row['term'])
        doc = lesson_docs[key].setdefault(
            (row['unit'], row['lesson']), collections.Counter()
        )
        for word in tokens(row['prompt']) + tokens(row['explanation']):
            doc[word] += 1

    old = json.load(open('/tmp/old_bank.json'))
    tf_rows = [row for row in old if row[2] == 'tf']
    out, skipped, rejected = [], [], []
    seq = collections.Counter()
    for row in tf_rows:
        question_id, prompt, difficulty = row[0], row[3], row[4]
        answer = row[6]
        explanation = row[8] if len(row) > 8 and isinstance(row[8], str) else ''
        key = parse_id(question_id)
        if not key or key not in lesson_docs or answer not in ('صح', 'خطأ'):
            skipped.append(question_id)
            continue
        question_tokens = set(tokens(prompt) + tokens(explanation))
        best, best_score = None, 0.0
        for lesson_key, counts in lesson_docs[key].items():
            if not question_tokens:
                continue
            score = sum(1 for word in question_tokens if word in counts) / len(
                question_tokens
            )
            if score > best_score:
                best, best_score = lesson_key, score
        if not best or best_score < 0.4:
            skipped.append(question_id)
            continue
        if reject_reason({'options': ['صح', 'خطأ'], 'prompt': prompt,
                          'explanation': explanation}):
            rejected.append(question_id)
            continue

        grade, subject, term = key
        code = re.match(r'G\dT\d-([A-Z]+)', question_id).group(1)
        seq[(grade, term, code)] += 1
        new_id = f'G{grade}T{term}-{code}-TF-{seq[(grade, term, code)]:03d}'
        level = difficulty if difficulty in (1, 2, 3) else 1
        lang = 'en' if subject == 'english' else 'ar'
        index = 0 if answer == 'صح' else 1
        out.append(
            'insert into v2.questions (id, pack_id, subject_id, grade, term, '
            'unit, lesson, difficulty, prompt, options, correct_index, '
            'explanation, kind, accepted_answers, lang)\n'
            f"values ({escape(new_id)}, (select id from v2.content_packs "
            f"where is_active limit 1), {escape(subject)}, {grade}, {term}, "
            f"{escape(best[0])}, {escape(best[1])}, {level}, "
            f"{escape(prompt)}, '[\"صح\", \"خطأ\"]'::jsonb, {index}, "
            f"{escape(explanation)}, 'true_false', '[]'::jsonb, "
            f"{escape(lang)})\n"
            'on conflict (id) do nothing;\n'
        )

    with open('/downloads/sql_paste/true_false_questions.txt', 'w') as handle:
        handle.write('\n'.join(out))
    print('written', len(out), '| skipped (no lesson)', len(skipped),
          '| rejected by filter', len(rejected))


if __name__ == '__main__':
    main()
