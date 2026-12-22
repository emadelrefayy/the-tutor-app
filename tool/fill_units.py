# -*- coding: utf-8 -*-
"""
تعبئة الوحدة الفاضية لأسئلة الترم الأول من فهارس كتب الوزارة.

المصدر: /downloads/term1_index/books/*.json  (فهرس لكل كتاب: وحدة → دروس)

الطريقة:
  1. عنوان الدرس في الداتابيز يتطابق مع عنوان درس في الفهرس:
     تطابق تام بعد التطبيع، أو واحد جوه التاني، أو ٧٠٪ من الكلمات زي بعض.
  2. رياضيات: رقم الدرس المطبوع "Lesson 1-5" / "الدرس ١-٥" يدّي رقم الفصل،
     واسم الفصل من الفهرس (الكتاب هو اللي بيرقّم، إحنا مش بنخترع).
  3. أي حاجة مش متأكدين منها بتفضل فاضية وبتتسجل في ملف.

الاستخدام:
    python3 fill_units.py            # معاينة + كتابة خطة في unit_fill_plan.csv
    python3 fill_units.py --report   # المعاينة بس
"""
import csv, json, os, re, sys, collections, unicodedata, difflib

BASE = '/workspace/ar_import'
INDEX_DIR = '/downloads/term1_index/books'
PLAN = os.path.join(BASE, 'unit_fill_plan.csv')
UNDETERMINED = os.path.join(BASE, 'unit_undetermined.csv')

# (subject, grade) -> ملف الفهرس
BOOKS = {
    ('arabic', '1'): 'g1_g1_Arabic_language_prim1_t1.json',
    ('arabic', '2'): 'g2_g2_Arabic_language_prim2_t1.json',
    ('arabic', '3'): 'g3_g3_Arabic_language_prim3_t1.json',
    ('arabic', '4'): 'g4_g4_Arabic_language_prim4_t1.json',
    ('arabic', '5'): 'g5_g5_Arabic_langugae_prim5_t1.json',
    ('arabic', '6'): 'g6_arabic.json',
    ('english', '1'): 'g1_english.json',
    ('english', '2'): 'g2_english.json',
    ('english', '3'): 'g3_english.json',
    ('english', '4'): 'g4_english.json',
    ('english', '5'): 'g5_english.json',
    ('english', '6'): 'g6_english.json',
    ('islamic_religion', '1'): 'g1_g1_Islamic_religion_prim1_t1.json',
    ('islamic_religion', '2'): 'g2_islamic.json',
    ('islamic_religion', '3'): 'g3_islamic.json',
    ('islamic_religion', '4'): 'g4_islamic.json',
    ('islamic_religion', '5'): 'g5_islamic.json',
    ('islamic_religion', '6'): 'g6_g6_Islamic_Education_Primary6_T1.json',
    ('math', '2'): 'g2_math_en.json',
    ('math', '3'): 'g3_math_en.json',
    ('math', '4'): 'g4_math_en.json',
    ('science', '4'): 'g4_science_en.json',
    ('science', '5'): 'g5_science_en.json',
    ('science', '6'): 'g6_science_en.json',
    ('social_studies', '4'): 'g4_social_studies.json',
    ('social_studies', '5'): 'g5_social_studies.json',
}

AR_DIAC = re.compile(r'[\u064B-\u0652\u0670\u0640]')
STOP = set("""lesson lessons unit chapter part
الدرس الوحدة الفصل الجزء""".split())


def norm(s):
    s = str(s or '')
    s = AR_DIAC.sub('', s)
    s = unicodedata.normalize('NFKD', s)
    s = s.replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا').replace('ى', 'ي').replace('ة', 'ه')
    s = s.replace('ﷺ', ' ')
    s = s.translate(str.maketrans('٠١٢٣٤٥٦٧٨٩', '0123456789'))
    s = re.sub(r'[^\w\s]', ' ', s)
    return ' '.join(s.lower().split())


def tokens(s):
    return [t for t in norm(s).split() if t not in STOP and len(t) > 1]


def nums(s):
    return set(re.findall(r'\d+', norm(s)))


def load_book(fname):
    path = os.path.join(INDEX_DIR, fname)
    if not os.path.exists(path):
        return None
    d = json.load(open(path, encoding='utf-8'))
    items, chapters = [], []
    for u in d.get('units') or []:
        unit = (u.get('unit') or u.get('title') or '').strip()
        for it in (u.get('items') or u.get('lessons') or []):
            title = (it.get('title') if isinstance(it, dict) else it) or ''
            if str(title).strip():
                items.append((unit, str(title).strip()))
    for i, c in enumerate(d.get('chapters') or [], start=1):
        chapters.append((i, (c.get('chapter') or '').strip(), (c.get('title') or '').strip()))
    return {'items': items, 'chapters': chapters, 'raw': d}


GENERIC = ('مراجعه عامه', 'مراجعه نهائيه', 'الفصل الدراسي', 'امتحان', 'اختبار',
           'assessment', 'review', 'revision', 'quiz', 'final', 'general')


def is_generic(lesson):
    """عنوان عام بيغطي أكتر من وحدة — مينفعش يتنسب لوحدة."""
    n = norm(lesson)
    if any(g in n for g in GENERIC):
        return True
    return False


def best_match(lesson, items):
    """يرجّع (unit, title, rule) أو None — بقواعد متحفظة: رقم مختلف = رفض."""
    n = norm(lesson)
    if not n or is_generic(lesson):
        return None
    nl = nums(lesson)
    # 1) تطابق تام
    for unit, title in items:
        if norm(title) == n:
            return unit, title, 'exact'
    tl = set(tokens(lesson))
    cands = []
    for unit, title in items:
        nt = norm(title)
        if nums(title) and nl and nums(title) != nl:
            continue          # رقم مختلف = عنوان تاني
        tt = set(tokens(title))
        if not tt or not tl:
            continue
        inter = len(tl & tt)
        if inter < 2:
            continue
        jac = inter / len(tl | tt)
        contain = (len(nt) >= 8 and (nt in n or n in nt))
        ratio = difflib.SequenceMatcher(None, n, nt).ratio()
        score = max(jac, ratio, 0.6 if contain else 0)
        if jac >= 0.6 or (ratio >= 0.92 and inter >= 3) or contain:
            cands.append((score, unit, title, 'contains' if contain else ('tokens' if jac >= 0.6 else 'similar')))
    if not cands:
        return None
    cands.sort(reverse=True)
    top = cands[0]
    if len(cands) > 1 and cands[1][1] != top[1] and abs(cands[1][0] - top[0]) < 0.05:
        return None            # غامض: أكتر من وحدة بنفس الدرجة
    return top[1], top[2], top[3]


CHAPTER_RE = re.compile(r'(?:lesson|الدرس|chapter|الفصل)\s*[:\-]?\s*([0-9٠-٩]+)\s*[-–]\s*([0-9٠-٩]+)', re.I)
CHAPTER_ONLY = re.compile(r'(?:chapter|الفصل)\s*[:\-]?\s*([0-9٠-٩]+)', re.I)


def ar2en(s):
    return s.translate(str.maketrans('٠١٢٣٤٥٦٧٨٩', '0123456789'))


def chapter_unit(lesson, book):
    """رياضيات: رقم الفصل من ترقيم الكتاب نفسه."""
    m = CHAPTER_RE.search(ar2en(str(lesson)))
    num = int(m.group(1)) if m else None
    if num is None:
        m = CHAPTER_ONLY.search(ar2en(str(lesson)))
        num = int(m.group(1)) if m else None
    if num is None or not book['chapters']:
        return None
    for i, label, title in book['chapters']:
        if i == num and title:
            return f'{label}: {title}' if label else title, 'chapter_number'
    return None


def main():
    report_only = '--report' in sys.argv
    rows = list(csv.DictReader(open(os.path.join(BASE, 'bank_source_index.csv'), encoding='utf-8')))
    empty = [r for r in rows if not r['unit'].strip()]
    cache = {}
    plan, und = [], []
    stats = collections.Counter()
    samples = collections.defaultdict(list)
    for r in empty:
        key = (r['subject'], r['grade'])
        if key not in cache:
            cache[key] = load_book(BOOKS[key]) if key in BOOKS else None
        book = cache[key]
        if book is None:
            und.append([r['question_id'], r['subject'], r['grade'], r['lang'], r['lesson'], 'مفيش فهرس للكتاب'])
            stats['no_book'] += 1
            continue
        hit = None
        rule = None
        if r['subject'] == 'math':
            got = chapter_unit(r['lesson'], book)
            if got:
                hit, rule = got
        if not hit and book['items']:
            got = best_match(r['lesson'], book['items'])
            if got:
                hit, matched_title, rule = got
        if hit:
            plan.append([r['question_id'], r['subject'], r['grade'], r['lang'], r['lesson'], hit, rule])
            stats['filled'] += 1
            if len(samples[key]) < 3:
                samples[key].append((r['lesson'], hit, rule))
        else:
            why = 'الفهرس فيه عناوين وحدات بس بدون دروس' if not book['items'] else 'عنوان الدرس مش في الفهرس'
            if r['subject'] in ('science',) or 'Assessment' in r['lesson'] or 'السؤال' in r['lesson']:
                why = 'عنوان الدرس هو عنوان تمرين/تقييم مش درس'
            und.append([r['question_id'], r['subject'], r['grade'], r['lang'], r['lesson'], why])
            stats['undetermined'] += 1

    print("empty before:", len(empty))
    print("filled:", stats['filled'], " undetermined:", stats['undetermined'], " no book:", stats['no_book'])
    by = collections.Counter((p[1], p[2]) for p in plan)
    print("\nfilled by group:")
    for k in sorted(by):
        print(f"  {k[0]:16s} g{k[1]}  {by[k]}")
    print("\nsamples:")
    for k in sorted(samples):
        print(" ", k)
        for s in samples[k]:
            print("    ", s[0], "->", s[1], f"({s[2]})")
    if not report_only:
        with open(PLAN, 'w', newline='', encoding='utf-8') as f:
            w = csv.writer(f)
            w.writerow(['question_id', 'subject', 'grade', 'lang', 'lesson', 'unit', 'rule'])
            w.writerows(plan)
        with open(UNDETERMINED, 'w', newline='', encoding='utf-8') as f:
            w = csv.writer(f)
            w.writerow(['question_id', 'subject', 'grade', 'lang', 'lesson', 'reason'])
            w.writerows(und)
        print("\nwritten", PLAN, len(plan), "and", UNDETERMINED, len(und))


if __name__ == '__main__':
    main()
