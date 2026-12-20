-- خريطة المطابقة بين game.students وv2.students (واحد-لواحد) — قراءة بس، مفيش أي كتابة.

-- الخريطة واحد-لواحد: كل طالب في game.students بيطلع له student_id واحد في v2
-- أو بيطلع «مش متطابق» مع السبب. قواعد المطابقة:
--   ١) الاسم الموحّد + نفس الصف، والاسم فريد على الطرفين → مطابق.
--   ٢) الاسم الموحّد فريد على الطرفين بس الصف مختلف → مطابق بالاسم، والرصيد
--      بيتكتب في صف الطالب في v2 (هو صفه الحالي).
--   ٣) أي حالة تانية (اسم متكرر، مش موجود، من غير اسم، حساب تجريبي، متقاعد)
--      → مش متطابقة، وبتتطبع بالسبب.
-- الاسم بيتقصّ على ٤٠ حرف في الطرفين قبل المقارنة، عشان الطالب اللي اسمه طويل
-- ما يقعش بسبب القص.


-- كل جملة تحت بتشتغل لوحدها. مفيش جدول مؤقت ولا اعتماد على جملة قبلها.

-- ======================================================================
-- ١) عدد كل نوع مطابقة
-- كام صف في كل نوع. اللي بيعدّي للكتابة هما same_name_and_grade وsame_name_only.
-- ======================================================================
with map as (with old as (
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
)
select match_kind as "نوع المطابقة", count(*) as "صفوف"
from map
group by match_kind
order by 2 desc;

-- ======================================================================
-- ٢) الأرقام الكبيرة: القديم والجديد واللي هيتكتب
-- مجموع الأرصدة القديمة، ومجموع اللي في v2 دلوقتي، ومجموع اللي هيتكتب، وعدد كل حالة — قبل أي كتابة.
-- ======================================================================
with map as (with old as (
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
)
select (select coalesce(sum(balance_in_v2_grade), 0) from map where match_kind in ('same_name_and_grade','same_name_only')) as "مجموع اللي هيتكتب",
       (select coalesce(sum(b.balance), 0) from v2.balances b
         where b.student_id in (select student_id from map where match_kind in ('same_name_and_grade','same_name_only'))) as "المجموع في v2 دلوقتي",
       (select count(*) from map where match_kind in ('same_name_and_grade','same_name_only')) as "صفوف هتتكتب",
       (select count(*) from map where match_kind not in ('same_name_and_grade','same_name_only')) as "صفوف مش هتتكتب";

-- ======================================================================
-- ٣) الخريطة كاملة
-- كل صف: كود الجهاز والاسم في game، والـid والاسم والصف في v2، ونوع المطابقة، والرصيد اللي هياخده. ده اللي تراجعه قبل الكتابة.
-- ======================================================================
with map as (with old as (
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
)
select name as "الاسم في game", game_grade as "صف game",
       coalesce(v2_name, '—') as "الاسم في v2", coalesce(student_no::text, '—') as "رقمه",
       coalesce(v2_grade::text, '—') as "صف v2", match_kind as "نوع المطابقة",
       coalesce(balance_in_v2_grade::text, '—') as "الرصيد في صف v2",
       coalesce(last_any_balance::text, '—') as "رصيد آخر جلسة",
       coalesce(last_session_grade::text, '—') as "صف آخر جلسة",
       coalesce(student_id::text, '—') as "student_id"
from map
order by match_kind, v2_grade nulls last, v2_name;

-- ======================================================================
-- ٤) اللي مش هيتكتب وليه
-- الحالات المستبعدة بالسبب: من غير اسم، حساب تجريبي، مش في v2، أو غامض.
-- ======================================================================
with map as (with old as (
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
)
select match_kind as "السبب", count(*) as "صفوف"
from map
where match_kind not in ('same_name_and_grade','same_name_only')
group by match_kind
order by 2 desc;
