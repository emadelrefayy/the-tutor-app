# بيبني ملف خريطة المطابقة (قراءة بس): كل صف في game.students ← student_id في v2.
#
#   python3 tool/build_map_sql.py → tool/sql/map_students_preview.sql
#
# الخريطة واحد-لواحد ومبنية على الـid، مش على الاسم وقت الكتابة. الاسم والصف
# بيستخدموا في المطابقة بس، وبعد كده كل كتابة بتبقى على student_id بالظبط.
# الصفوف الغامضة واللي من غير اسم والحسابات التجريبية بتتبعد كلها.

import os

NOTE = """-- الخريطة واحد-لواحد: كل طالب في game.students بيطلع له student_id واحد في v2
-- أو بيطلع «مش متطابق» مع السبب. قواعد المطابقة:
--   ١) الاسم الموحّد + نفس الصف، والاسم فريد على الطرفين → مطابق.
--   ٢) الاسم الموحّد فريد على الطرفين بس الصف مختلف → مطابق بالاسم، والرصيد
--      بيتكتب في صف الطالب في v2 (هو صفه الحالي).
--   ٣) أي حالة تانية (اسم متكرر، مش موجود، من غير اسم، حساب تجريبي، متقاعد)
--      → مش متطابقة، وبتتطبع بالسبب.
-- الاسم بيتقصّ على ٤٠ حرف في الطرفين قبل المقارنة، عشان الطالب اللي اسمه طويل
-- ما يقعش بسبب القص.
"""

BODY = """with old as (
  select st.id as old_id, st.device_code, st.grade as game_grade,
         left(btrim(coalesce(st.nickname, '')), 40) as name,
         v2.norm_name(left(btrim(coalesce(st.nickname, '')), 40)) as nm,
         st.is_test
  from game.students st
),
blocklist(word) as (
  values ('test'), ('testing'), ('تجربة'), ('تجريبي'), ('demo'), ('admin'),
         ('teacher'), ('زائر'), ('guest')
),
old_clean as (
  select o.*,
         (select count(*) from blocklist bl
           where v2.norm_name(lower(btrim(o.name))) = v2.norm_name(bl.word)) > 0 as blocked
  from old o
  where o.is_test = false
),
old_count as (
  select nm, count(*) as n from old_clean where nm <> '' and not blocked group by nm
),
v2_students as (
  select s.id, s.display_name, s.grade, s.student_no, s.retired_at,
         v2.norm_name(left(btrim(s.display_name), 40)) as nm
  from v2.students s
),
v2_active as (
  select * from v2_students where retired_at is null
),
v2_count as (
  select nm, count(*) as n from v2_active group by nm
),
latest_session as (
  select distinct on (s.student_id, s.grade)
         s.student_id, s.grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, s.grade, coalesce(s.ended_at, s.received_at) desc
),
last_any_grade as (
  select distinct on (s.student_id)
         s.student_id, s.grade as session_grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, coalesce(s.ended_at, s.received_at) desc
),
kinded as (
  select o.old_id, o.device_code, o.name, o.game_grade, o.nm, o.blocked,
         (select count(*) from v2_active x where x.nm = o.nm) as v2_same_name,
         (select count(*) from v2_active x where x.nm = o.nm and x.grade = o.game_grade) as v2_same_name_grade,
         (select count(*) from old_count x where x.nm = o.nm) as old_same_name
  from old_clean o
),
matched as (
  select k.*,
         case
           when k.nm = '' then 'no_name'
           when k.blocked then 'blocked_test_account'
           when k.v2_same_name_grade = 1 then 'same_name_and_grade'
           when k.v2_same_name = 1 and k.old_same_name = 1 then 'same_name_only'
           when k.v2_same_name > 1 then 'ambiguous'
           else 'not_in_v2'
         end as match_kind
  from kinded k
)
select m.old_id, m.device_code, m.name, m.game_grade, m.match_kind,
       case when m.match_kind in ('same_name_and_grade', 'same_name_only')
            then v.id end as student_id,
       case when m.match_kind in ('same_name_and_grade', 'same_name_only')
            then v.display_name end as v2_name,
       case when m.match_kind in ('same_name_and_grade', 'same_name_only')
            then v.grade end as v2_grade,
       case when m.match_kind in ('same_name_and_grade', 'same_name_only')
            then v.student_no end as student_no,
       ls.score as balance_in_v2_grade, ls.at as balance_at,
       la.session_grade as last_session_grade, la.score as last_any_balance,
       la.at as last_any_at
from matched m
left join lateral (
  select s.* from v2_active s
  where s.nm = m.nm
  order by (s.grade = m.game_grade) desc, s.grade, s.student_no
  limit 1
) v on true
left join latest_session ls on ls.student_id = m.old_id and ls.grade = v.grade
left join last_any_grade la on la.student_id = m.old_id
"""

SECTIONS = [
    ('١) عدد كل نوع مطابقة',
     'كام صف في كل نوع. اللي بيعدّي للكتابة هما same_name_and_grade وsame_name_only.',
     "with map as (" + BODY + ")\nselect match_kind as \"نوع المطابقة\", count(*) as \"صفوف\"\nfrom map\ngroup by match_kind\norder by 2 desc;"),
    ('٢) الأرقام الكبيرة: القديم والجديد واللي هيتكتب',
     'مجموع الأرصدة القديمة، ومجموع اللي في v2 دلوقتي، ومجموع اللي هيتكتب، '
     'وعدد كل حالة — قبل أي كتابة.',
     "with map as (" + BODY + ")\n"
     "select (select coalesce(sum(balance_in_v2_grade), 0) from map where match_kind in ('same_name_and_grade','same_name_only')) as \"مجموع اللي هيتكتب\",\n"
     "       (select coalesce(sum(b.balance), 0) from v2.balances b\n"
     "         where b.student_id in (select student_id from map where match_kind in ('same_name_and_grade','same_name_only'))) as \"المجموع في v2 دلوقتي\",\n"
     "       (select count(*) from map where match_kind in ('same_name_and_grade','same_name_only')) as \"صفوف هتتكتب\",\n"
     "       (select count(*) from map where match_kind not in ('same_name_and_grade','same_name_only')) as \"صفوف مش هتتكتب\";"),
    ('٣) الخريطة كاملة',
     'كل صف: كود الجهاز والاسم في game، والـid والاسم والصف في v2، ونوع المطابقة، '
     'والرصيد اللي هياخده. ده اللي تراجعه قبل الكتابة.',
     "with map as (" + BODY + ")\n"
     "select name as \"الاسم في game\", game_grade as \"صف game\",\n"
     "       coalesce(v2_name, '—') as \"الاسم في v2\", coalesce(student_no::text, '—') as \"رقمه\",\n"
     "       coalesce(v2_grade::text, '—') as \"صف v2\", match_kind as \"نوع المطابقة\",\n"
     "       coalesce(balance_in_v2_grade::text, '—') as \"الرصيد في صف v2\",\n"
     "       coalesce(last_any_balance::text, '—') as \"رصيد آخر جلسة\",\n"
     "       coalesce(last_session_grade::text, '—') as \"صف آخر جلسة\",\n"
     "       coalesce(student_id::text, '—') as \"student_id\"\n"
     "from map\norder by match_kind, v2_grade nulls last, v2_name;"),
    ('٤) اللي مش هيتكتب وليه',
     'الحالات المستبعدة بالسبب: من غير اسم، حساب تجريبي، مش في v2، أو غامض.',
     "with map as (" + BODY + ")\n"
     "select match_kind as \"السبب\", count(*) as \"صفوف\"\n"
     "from map\nwhere match_kind not in ('same_name_and_grade','same_name_only')\n"
     "group by match_kind\norder by 2 desc;"),
]


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    parts = ['-- خريطة المطابقة بين game.students وv2.students (واحد-لواحد) — قراءة بس، مفيش أي كتابة.',
             '', NOTE, '',
             '-- كل جملة تحت بتشتغل لوحدها. مفيش جدول مؤقت ولا اعتماد على جملة قبلها.', '']
    for name, why, sql in SECTIONS:
        parts.append('-- ' + '=' * 70)
        parts.append('-- ' + name)
        for line in why.split('\n'):
            parts.append('-- ' + line)
        parts.append('-- ' + '=' * 70)
        parts.append(sql.strip())
        parts.append('')
    path = os.path.join(here, 'sql', 'map_students_preview.sql')
    with open(path, 'w', encoding='utf-8') as handle:
        handle.write('\n'.join(parts).rstrip() + '\n')
    print('كتبت', path)


if __name__ == '__main__':
    main()
