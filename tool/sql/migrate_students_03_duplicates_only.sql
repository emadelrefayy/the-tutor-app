-- الأسماء المتكررة في اللعبة القديمة، ملف صغير لوحده — قراءة بس.

-- الهوية: الاسم + الصف. الاسم بيتوحّد بنفس دالة v2 (تشكيل، همزات، مسافات).
-- is_test = true مش طالب. اللي مالوش اسم بيتساب. الاسم المتكرر في نفس الصف
-- ما بيتنقلش ولا بيتدمج: بيتطبع في قايمة وإماد هو اللي يقرر.


-- كل جملة تحت بتشتغل لوحدها. مفيش جدول مؤقت ولا اعتماد على جملة
-- قبلها، فالملف بيتلصق ويتنفّذ زي ما هو في أي SQL editor.

-- ======================================================================
-- الأسماء المتكررة في نفس الصف
-- كل اسم اتكرر في نفس الصف بعد توحيد الاسم: أكواد الأجهزة، ورصيد كل جهاز، وآخر جلسة. دول مش هيتنقلوا. القرار لإيماد: مين الطالب الحقيقي.
-- ======================================================================
with old as (
  select st.id, st.device_code, st.nickname, st.grade, st.is_test,
         st.created_at, st.last_seen_at,
         left(btrim(coalesce(st.nickname, '')), 40) as name,
         v2.norm_name(coalesce(st.nickname, '')) as nm
  from game.students st
  where st.is_test = false
),
blocklist(word) as (
  values ('test'), ('testing'), ('تجربة'), ('تجريبي'), ('demo'), ('admin'),
         ('teacher'), ('زائر'), ('guest')
),
named as (
  select o.*,
         count(*) over (partition by o.nm, o.grade) as dup,
         (select count(*) from v2.students s
           where v2.norm_name(s.display_name) = o.nm
             and s.grade = o.grade and s.retired_at is null) as in_v2,
         (select count(*) from blocklist bl
           where v2.norm_name(lower(btrim(coalesce(o.nickname, '')))) = v2.norm_name(bl.word)) > 0 as blocked
  from old o
),
latest as (
  select distinct on (s.student_id, s.grade)
         s.student_id, s.grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, s.grade, coalesce(s.ended_at, s.received_at) desc
),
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
order by d.grade, 2;
