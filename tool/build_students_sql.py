# بيبني ملفين نقل الطلبة من game.students لـ v2.students.
#
#   python3 tool/build_students_sql.py
#   → tool/sql/migrate_students_01_duplicates.sql  (قراءة بس: الأسماء المتكررة)
#     tool/sql/migrate_students_02_create.sql      (إنشاء الطلبة الفريدين)
#
# نفس قواعد ملفات الأرصدة: كل جملة مستقلة، مفيش temp table، مفيش اعتماد بين
# الجمل، وأول سطر --. عشان تشتغل في أي SQL editor مهما كان بيعمل commit إمتى.
#
# القواعد:
#   * is_test = true بيتساب.
#   * اللي مالوش اسم بيتساب، وبيتطبع في قايمة لوحده.
#   * الهوية: الاسم + الصف. الاسم المتكرر في نفس الصف ما بيتنقلش ولا بيتدمج،
#     وبيتطبع بكل أكواد أجهزته ورصيد كل واحد عشان إيماد يقرر.
#   * اللي اسمه فريد في صفه بيتنقل برقم متسلسل في صفه (max + 1) زي v2.

import os

NOTE = """-- الهوية: الاسم + الصف. الاسم بيتوحّد بنفس دالة v2 (تشكيل، همزات، مسافات).
-- is_test = true مش طالب. اللي مالوش اسم بيتساب. الاسم المتكرر في نفس الصف
-- ما بيتنقلش ولا بيتدمج: بيتطبع في قايمة وإماد هو اللي يقرر.
"""

# الطلبة الحقيقيين من game، ومعاهم الاسم الموحّد وعدد التكرار في نفس الصف.
BLOCK = """blocklist(word) as (
  values ('test'), ('testing'), ('تجربة'), ('تجريبي'), ('demo'), ('admin'),
         ('teacher'), ('زائر'), ('guest')
),
"""

STUDENTS = """with old as (
  select st.id, st.device_code, st.nickname, st.grade, st.is_test,
         st.created_at, st.last_seen_at,
         left(btrim(coalesce(st.nickname, '')), 40) as name,
         v2.norm_name(coalesce(st.nickname, '')) as nm
  from game.students st
  where st.is_test = false
),
""" + BLOCK + """named as (
  select o.*,
         count(*) over (partition by o.nm, o.grade) as dup,
         (select count(*) from v2.students s
           where v2.norm_name(s.display_name) = o.nm
             and s.grade = o.grade and s.retired_at is null) as in_v2,
         (select count(*) from blocklist bl
           where v2.norm_name(lower(btrim(coalesce(o.nickname, '')))) = v2.norm_name(bl.word)) > 0 as blocked
  from old o
)"""

# رصيد كل جهاز: score آخر جلسة في نفس الصف.
BALANCE_BODY = """latest as (
  select distinct on (s.student_id, s.grade)
         s.student_id, s.grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, s.grade, coalesce(s.ended_at, s.received_at) desc
)"""

DUP = STUDENTS + """,
""" + BALANCE_BODY + """,
dup as (
  select * from named where dup > 1 and nm <> ''
)
select d.grade as "الصف",
       string_agg(distinct d.name, ' / ') as "الأسماء زي ما هي مكتوبة",
       count(*) as "عدد الأجهزة",
       string_agg(d.device_code, ' , ' order by d.device_code) as "أكواد الأجهزة",
       string_agg(coalesce(l.score::text, '—'), ' , ' order by d.device_code) as "رصيد كل جهاز",
       max(l.at) as "آخر جلسة"
from dup d
left join latest l on l.student_id = d.id and l.grade = d.grade
group by d.grade, d.nm
order by d.grade, 2;"""

REPORT_SECTIONS = [
    ('٠) ملخّص',
     'كام طالب حقيقي، وكام واحد جاهز للنقل، وكام متكرر، وكام من غير اسم، '
     'وكام موجود في v2 بالفعل.',
     STUDENTS + """
select count(*)                                          as "طلبة حقيقيين",
       count(*) filter (where nm <> '' and dup = 1 and in_v2 = 0
                          and grade is not null and not blocked) as "جاهزين للنقل",
       count(*) filter (where nm <> '' and dup > 1)      as "صفوف بأسماء متكررة",
       count(*) filter (where nm = '')                   as "من غير اسم",
       count(*) filter (where blocked)                   as "حسابات تجريبية محجوبة",
       count(*) filter (where grade is null)             as "من غير صف",
       count(*) filter (where in_v2 > 0)                 as "موجودين في v2 بالفعل"
from named;"""),
    ('١) الأسماء المتكررة',
     'كل اسم اتكرر في نفس الصف: أكواد الأجهزة، ورصيد كل جهاز، وآخر جلسة. '
     'دول مش هيتنقلوا. القرار لإيماد: مين الطالب الحقيقي.',
     DUP),
    ('٢) من غير اسم أو من غير صف',
     'صفوف ملهاش اسم، أو ملهاش صف، في اللعبة القديمة. مش هتتنقل، ومحتاجة '
     'اسم/صف من إيماد.',
     STUDENTS + """
select device_code as "كود الجهاز", grade as "الصف", created_at as "أول ظهور",
       last_seen_at as "آخر ظهور"
from named
where nm = '' or grade is null
order by grade nulls last, last_seen_at desc;"""),
    ('٣) حسابات تجريبية محجوبة',
     'أسماء بعد التنضيف (تشكيل ومسافات وحروف كبيرة) طلعت من قايمة أسماء '
     'الاختبار: test, testing, تجربة, تجريبي, demo, admin, teacher, زائر, guest. '
     'دول مش هيتنقلوا.',
     STUDENTS + """
select device_code as "كود الجهاز", nickname as "الاسم زي ما هو", grade as "الصف",
       last_seen_at as "آخر ظهور"
from named
where blocked
order by grade nulls last, nickname;"""),
    ('٤) اللي هيتنقل',
     'كل طالب اسمه فريد في صفه ومش موجود في v2، والرقم اللي هياخده في صفه.',
     STUDENTS + """,
fresh as (
  select * from named
  where nm <> '' and dup = 1 and in_v2 = 0 and grade is not null and not blocked
)
select grade as "الصف", name as "الاسم",
       (select coalesce(max(s.student_no), 0) from v2.students s where s.grade = f.grade)
         + row_number() over (partition by grade order by created_at, device_code) as "الرقم",
       device_code as "كود الجهاز", last_seen_at as "آخر ظهور"
from fresh f
order by grade, "الرقم";"""),
]

CREATE_SECTIONS = [
    ('١) إنشاء الطلبة',
     'بيدخل الطلبة اللي اسمهم فريد في صفهم ومش موجودين في v2. الأسماء المتكررة '
     'واللي من غير اسم مش بتتنقل. بيتشغّل أكتر من مرة بأمان: اللي اتنقل قبل كده '
     'مش بيتنقل تاني.',
     STUDENTS + """,
fresh as (
  select * from named
  where nm <> '' and dup = 1 and in_v2 = 0 and grade is not null and not blocked
),
numbered as (
  select f.*,
         (select coalesce(max(s.student_no), 0) from v2.students s where s.grade = f.grade)
           + row_number() over (partition by f.grade order by f.created_at, f.device_code) as no
  from fresh f
)
insert into v2.students (display_name, grade, student_no)
select name, grade::smallint, no
from numbered
returning display_name as "الاسم", grade as "الصف", student_no as "الرقم";"""),
    ('٢) أسرار الدخول',
     'كل طالب جديد محتاج صف في student_secrets (الرقم السري بيتحط أول دخول). '
     'اللي ليه صف مش بيتلمس.',
     """insert into v2.student_secrets (student_id)
select s.id
from v2.students s
where s.retired_at is null
  and not exists (select 1 from v2.student_secrets x where x.student_id = s.id);"""),
    ('٣) صف رصيد فاضي',
     'صف رصيد بصفر لكل طالب، زي اللي teacher_add_student بيعمله. الرصيد القديم '
     'بعد كده بيتكتب فوقه في ملف الأرصدة.',
     """insert into v2.balances (student_id, grade, balance)
select s.id, s.grade, 0
from v2.students s
where s.retired_at is null
  and not exists (select 1 from v2.balances b
                   where b.student_id = s.id and b.grade = s.grade);"""),
    ('٤) التحقّق',
     'الطلبة اللي في v2 بعد الإنشاء، مقسّمين على الصفوف.',
     """select grade as "الصف", count(*) as "طلبة",
       min(student_no) as "أول رقم", max(student_no) as "آخر رقم"
from v2.students
where retired_at is null
group by grade
order by grade;"""),
]


def build(title, sections):
    parts = [title, '', NOTE, '',
             '-- كل جملة تحت بتشتغل لوحدها. مفيش جدول مؤقت ولا اعتماد على جملة',
             '-- قبلها، فالملف بيتلصق ويتنفّذ زي ما هو في أي SQL editor.', '']
    for name, why, sql in sections:
        parts.append('-- ' + '=' * 70)
        parts.append('-- ' + name)
        for line in why.split('\n'):
            parts.append('-- ' + line)
        parts.append('-- ' + '=' * 70)
        parts.append(sql.strip())
        parts.append('')
    return '\n'.join(parts).rstrip() + '\n'


DUP_ONLY_SECTIONS = [
    ('الأسماء المتكررة في نفس الصف',
     'كل اسم اتكرر في نفس الصف بعد توحيد الاسم: أكواد الأجهزة، ورصيد كل جهاز، '
     'وآخر جلسة. دول مش هيتنقلوا. القرار لإيماد: مين الطالب الحقيقي.',
     DUP),
]


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    for name, title, sections in (
        ('migrate_students_01_duplicates.sql',
         '-- قايمة أسماء الطلبة المتكررة من اللعبة القديمة — قراءة بس، مفيش أي كتابة.',
         REPORT_SECTIONS),
        ('migrate_students_02_create.sql',
         '-- إنشاء طلبة v2 من اللعبة القديمة — بيكتب في v2.students وأسرار الدخول وصف الرصيد الفاضي.',
         CREATE_SECTIONS),
        ('migrate_students_03_duplicates_only.sql',
         '-- الأسماء المتكررة في اللعبة القديمة، ملف صغير لوحده — قراءة بس.',
         DUP_ONLY_SECTIONS),
    ):
        path = os.path.join(here, 'sql', name)
        with open(path, 'w', encoding='utf-8') as handle:
            handle.write(build(title, sections))
        print('كتبت', path, len(open(path, encoding='utf-8').read().splitlines()), 'سطر')


if __name__ == '__main__':
    main()
