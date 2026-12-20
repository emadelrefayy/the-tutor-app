-- تشخيص مطابقة الأرصدة: ليه الطلبة مش لاقيين نفسهم في v2 — قراءة بس، مفيش أي كتابة.

-- بيجاوب على سؤال واحد: ليه الطالب اللي في game.students مش لاقي نفسه في
-- v2.students. المقارنة في ملف الأرصدة على (v2.norm_name(الاسم) + الصف)،
-- فالتشخيص بيقسّم الصفوف لأربع حالات: مطابق، الاسم زي والصف مختلف، الصف زي
-- والاسم مختلف، ولا حاجة قريبة. والحالة اللي فيها العدد الكبير هي السبب.


-- كل جملة تحت بتشتغل لوحدها. مفيش جدول مؤقت ولا اعتماد على جملة قبلها.

-- ======================================================================
-- ١) توزيع الحالات
-- نفس تصنيف ملف الأرصدة بالظبط، عشان نتأكد إننا بنشوف نفس الأرقام.
-- ======================================================================
with latest as (
  select distinct on (s.student_id, s.grade)
         s.student_id, s.grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, s.grade, coalesce(s.ended_at, s.received_at) desc
),
grades as (
  select l.student_id, l.grade from latest l
  union all
  select st.id, st.grade
  from game.students st
  where st.is_test = false and st.grade is not null
    and not exists (select 1 from latest l where l.student_id = st.id)
),
old as (
  select st.id as old_id, st.device_code, st.nickname, g.grade,
         v2.norm_name(coalesce(st.nickname, '')) as nm
  from game.students st
  join grades g on g.student_id = st.id
  where st.is_test = false
),
v2_students as (
  select s.id, s.display_name, s.grade, s.student_no,
         v2.norm_name(s.display_name) as nm
  from v2.students s
  where s.retired_at is null
),
plan as (
  select o.*,
         (select count(*) from v2_students v where v.nm = o.nm and v.grade = o.grade) as same_name_grade,
         (select count(*) from v2_students v where v.nm = o.nm) as same_name_any_grade,
         (select count(*) from v2_students v where v.grade = o.grade) as same_grade_any_name
  from old o
)
select case
         when nm = '' then 'no_name'
         when same_name_grade = 0 then 'unmatched'
         when same_name_grade > 1 then 'ambiguous'
         else 'matched'
       end as "الحالة", count(*) as "صفوف"
from plan
group by 1
order by 2 desc;

-- ======================================================================
-- ٢) ليه مش متطابق
-- الحالة اللي عددها كبير هي السبب: الاسم زي والصف مختلف؟ الصف زي والاسم مختلف؟ ولا حاجة قريبة؟
-- ======================================================================
with latest as (
  select distinct on (s.student_id, s.grade)
         s.student_id, s.grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, s.grade, coalesce(s.ended_at, s.received_at) desc
),
grades as (
  select l.student_id, l.grade from latest l
  union all
  select st.id, st.grade
  from game.students st
  where st.is_test = false and st.grade is not null
    and not exists (select 1 from latest l where l.student_id = st.id)
),
old as (
  select st.id as old_id, st.device_code, st.nickname, g.grade,
         v2.norm_name(coalesce(st.nickname, '')) as nm
  from game.students st
  join grades g on g.student_id = st.id
  where st.is_test = false
),
v2_students as (
  select s.id, s.display_name, s.grade, s.student_no,
         v2.norm_name(s.display_name) as nm
  from v2.students s
  where s.retired_at is null
),
plan as (
  select o.*,
         (select count(*) from v2_students v where v.nm = o.nm and v.grade = o.grade) as same_name_grade,
         (select count(*) from v2_students v where v.nm = o.nm) as same_name_any_grade,
         (select count(*) from v2_students v where v.grade = o.grade) as same_grade_any_name
  from old o
)
select case
         when same_name_grade > 0 then 'مطابق (الاسم + الصف)'
         when same_name_any_grade > 0 then 'الاسم زي… والصف مختلف'
         when same_grade_any_name > 0 then 'الصف زي… والاسم مختلف'
         else 'ولا حاجة قريبة'
       end as "السبب", count(*) as "صفوف"
from plan
group by 1
order by 2 desc;

-- ======================================================================
-- ٣) خمسة أمثلة مش متطابقة، جنب بعض
-- الاسم القديم زي ما هو، والاسم في v2 زي ما هو، والصف في الاتنين، ونتيجة v2.norm_name على كل واحد — والاتنين ورا بعض في نفس السطر.
-- ======================================================================
with latest as (
  select distinct on (s.student_id, s.grade)
         s.student_id, s.grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, s.grade, coalesce(s.ended_at, s.received_at) desc
),
grades as (
  select l.student_id, l.grade from latest l
  union all
  select st.id, st.grade
  from game.students st
  where st.is_test = false and st.grade is not null
    and not exists (select 1 from latest l where l.student_id = st.id)
),
old as (
  select st.id as old_id, st.device_code, st.nickname, g.grade,
         v2.norm_name(coalesce(st.nickname, '')) as nm
  from game.students st
  join grades g on g.student_id = st.id
  where st.is_test = false
),
v2_students as (
  select s.id, s.display_name, s.grade, s.student_no,
         v2.norm_name(s.display_name) as nm
  from v2.students s
  where s.retired_at is null
),
plan as (
  select o.*,
         (select count(*) from v2_students v where v.nm = o.nm and v.grade = o.grade) as same_name_grade,
         (select count(*) from v2_students v where v.nm = o.nm) as same_name_any_grade,
         (select count(*) from v2_students v where v.grade = o.grade) as same_grade_any_name
  from old o
),
v2_sample as (
  select s.grade, s.student_no, s.display_name, v2.norm_name(s.display_name) as nm
  from v2.students s
  where s.retired_at is null
),
unmatched as (
  select * from plan where same_name_grade = 0 and nm <> '' limit 5
)
select u.nickname as "الاسم في game",
       u.nm as "norm(game)",
       u.grade as "صف game",
       v.display_name as "الاسم في v2",
       v.nm as "norm(v2)",
       v.grade as "صف v2",
       (u.nm = v.nm) as "الاسم متطابق؟",
       (u.grade = v.grade) as "الصف متطابق؟"
from unmatched u
left join lateral (
  select * from v2_sample s
  order by (s.nm = u.nm) desc, (s.grade = u.grade) desc, s.grade, s.student_no
  limit 1
) v on true
order by u.grade;

-- ======================================================================
-- ٤) صف الطالب في game مقابل صفوف جلساته
-- لو الصف في game.students مختلف عن الصف المسجّل في game.sessions، فالمطابقة على (الاسم + صف الجلسة) هتقع كلها. الجدول ده بيوريك الاتنين جنب بعض.
-- ======================================================================
select st.grade as "صف الطالب في game",
       (select string_agg(distinct s.grade::text, ' , ' order by s.grade::text)
          from game.sessions s where s.student_id = st.id) as "صفوف الجلسات",
       count(s.id) as "عدد الجلسات"
from game.students st
left join game.sessions s on s.student_id = st.id
where st.is_test = false
group by st.id, st.grade
order by st.grade nulls last
limit 20;

-- ======================================================================
-- ٥) الاسم والصف في v2 — أول ١٥
-- عشان تشوف بعينك إزاي الأسماء اتخزنت في v2 بعد الإنشاء.
-- ======================================================================
select grade as "الصف", student_no as "الرقم", display_name as "الاسم في v2",
       v2.norm_name(display_name) as "norm(v2)"
from v2.students
where retired_at is null
order by grade, student_no
limit 15;

-- ======================================================================
-- ٦) الاسم في game — أول ١٥
-- ونفس الحاجة من الناحية التانية، عشان المقارنة تبقى مباشرة.
-- ======================================================================
select grade as "الصف", device_code as "كود الجهاز", nickname as "الاسم في game",
       v2.norm_name(coalesce(nickname, '')) as "norm(game)"
from game.students
where is_test = false
order by grade nulls last, device_code
limit 15;
