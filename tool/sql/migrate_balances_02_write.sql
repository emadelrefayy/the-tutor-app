-- نقل أرصدة الطلبة من اللعبة القديمة (schema game) إلى v2 — الكتابة في v2.balances بس.

-- ملاحظة على الرصيد: اللعبة القديمة بتحفظ رصيد كل صف على الموبايل، والرصيد
-- عندها هو state.score اللي بيتحمّل من المحفوظ في أول كل جولة، يعني تراكمي.
-- فآخر جلسة للطالب في الصف هي رصيده فيه. الجولة اللي بتوقف (ladder) بترجّع
-- الرصيد لأوله، فمجموع نقاط المحاولات ممكن يطلع أكبر من الرصيد الحقيقي،
-- وعشان كده بيتطبع للمقارنة بس ومش بيدخل الحساب.
-- صفوف is_test = true (زي Z999/test) مش طلبة، وبتتساب من كل حاجة.


-- كل جملة تحت بتشتغل لوحدها. مفيش جدول مؤقت ولا اعتماد على جملة
-- قبلها، فالملف بيتلصق ويتنفّذ زي ما هو في أي SQL editor.

-- ======================================================================
-- ١) الكتابة
-- بيكتب صفوف v2 اللي حالتها ready، وبس. الأرصدة اللي ليها أكتر من جهاز أو الغامضة أو المش متطابقة بتتساب. لو عايز تختار جهاز معيّن لطالب، حط كوده في السطر المكتوب تحت (pick) وشيل علامة --.
-- ======================================================================
with latest as (
  select distinct on (s.student_id, s.grade)
         s.student_id, s.grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, s.grade, coalesce(s.ended_at, s.received_at) desc
),
points as (
  select a.student_id, a.grade, sum(coalesce(a.points, 0)) as total_points, count(*) as answers
  from game.attempts a
  where a.grade is not null
  group by a.student_id, a.grade
),
grades as (
  select l.student_id, l.grade, l.score, l.at from latest l
  union all
  select st.id, st.grade, null::int, null::timestamptz
  from game.students st
  where st.is_test = false and st.grade is not null
    and not exists (select 1 from latest l where l.student_id = st.id)
),
old as (
  select st.id as old_id, st.device_code, st.nickname, g.grade,
         g.score as balance, g.at as last_session_at,
         p.total_points, p.answers,
         v2.norm_name(coalesce(st.nickname, '')) as nm
  from game.students st
  join grades g on g.student_id = st.id
  left join points p on p.student_id = st.id and p.grade = g.grade
  where st.is_test = false
),
v2_students as (
  select s.id, s.display_name, s.grade, s.student_no, v2.norm_name(s.display_name) as nm
  from v2.students s
  where s.retired_at is null
),
candidates as (
  select o.*,
         (select count(*) from v2_students v where v.nm = o.nm and v.grade = o.grade) as hits,
         (select count(*) from old o2 where o2.nm = o.nm and o2.grade = o.grade) as old_rows
  from old o
),
plan as (
  select c.*,
         v.id as student_id, v.display_name as v2_name, v.student_no as v2_no,
         b.balance as v2_balance, b.revision as v2_revision,
         case
           when c.nm = '' then 'no_name'
           when c.hits = 0 then 'unmatched'
           when c.hits > 1 then 'ambiguous'
           when c.old_rows > 1 then 'duplicate_old'
           when c.balance is null then 'no_sessions'
           when c.balance < 0 then 'negative'
           when c.balance = 0 then 'zero'
           when c.balance > 1000000 then 'suspicious'
           when b.student_id is not null and b.balance = c.balance and c.balance > 0 then 'already'
           when b.student_id is not null and (b.balance > 0 or b.revision > 0) then 'conflict'
           else 'ready'
         end as verdict
  from candidates c
  left join v2_students v on v.nm = c.nm and v.grade = c.grade and c.hits = 1
  left join v2.balances b on b.student_id = v.id and b.grade = c.grade
),
picked as (
  -- اختياري: أكواد الأجهزة اللي اخترتها للطلبة اللي ليهم أكتر من جهاز.
  select code from (values
    ('')            -- ← حط الكود هنا زي ('AAAAAAAA')
  ) as t(code)
),
target as (
  select student_id, grade, balance, last_session_at
  from plan
  where student_id is not null and last_session_at is not null
    and (verdict = 'ready'
         or (verdict = 'duplicate_old' and device_code in (select code from picked)))
)
insert into v2.balances as b (student_id, grade, balance, client_updated_at, revision, updated_at)
select student_id, grade::smallint, balance, last_session_at, 0, now()
from target
on conflict (student_id, grade) do update
  set balance           = excluded.balance,
      client_updated_at = excluded.client_updated_at,
      revision          = excluded.revision,
      updated_at        = now()
  where (b.balance = 0 and b.revision = 0)
     or (excluded.client_updated_at, excluded.revision) > (b.client_updated_at, b.revision);

-- ======================================================================
-- ٢) التحقّق
-- الأرقام بعد الكتابة: كام صف اتنقل، ومجموعه، وكام صف اتساب وليه.
-- ======================================================================
with latest as (
  select distinct on (s.student_id, s.grade)
         s.student_id, s.grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, s.grade, coalesce(s.ended_at, s.received_at) desc
),
points as (
  select a.student_id, a.grade, sum(coalesce(a.points, 0)) as total_points, count(*) as answers
  from game.attempts a
  where a.grade is not null
  group by a.student_id, a.grade
),
grades as (
  select l.student_id, l.grade, l.score, l.at from latest l
  union all
  select st.id, st.grade, null::int, null::timestamptz
  from game.students st
  where st.is_test = false and st.grade is not null
    and not exists (select 1 from latest l where l.student_id = st.id)
),
old as (
  select st.id as old_id, st.device_code, st.nickname, g.grade,
         g.score as balance, g.at as last_session_at,
         p.total_points, p.answers,
         v2.norm_name(coalesce(st.nickname, '')) as nm
  from game.students st
  join grades g on g.student_id = st.id
  left join points p on p.student_id = st.id and p.grade = g.grade
  where st.is_test = false
),
v2_students as (
  select s.id, s.display_name, s.grade, s.student_no, v2.norm_name(s.display_name) as nm
  from v2.students s
  where s.retired_at is null
),
candidates as (
  select o.*,
         (select count(*) from v2_students v where v.nm = o.nm and v.grade = o.grade) as hits,
         (select count(*) from old o2 where o2.nm = o.nm and o2.grade = o.grade) as old_rows
  from old o
),
plan as (
  select c.*,
         v.id as student_id, v.display_name as v2_name, v.student_no as v2_no,
         b.balance as v2_balance, b.revision as v2_revision,
         case
           when c.nm = '' then 'no_name'
           when c.hits = 0 then 'unmatched'
           when c.hits > 1 then 'ambiguous'
           when c.old_rows > 1 then 'duplicate_old'
           when c.balance is null then 'no_sessions'
           when c.balance < 0 then 'negative'
           when c.balance = 0 then 'zero'
           when c.balance > 1000000 then 'suspicious'
           when b.student_id is not null and b.balance = c.balance and c.balance > 0 then 'already'
           when b.student_id is not null and (b.balance > 0 or b.revision > 0) then 'conflict'
           else 'ready'
         end as verdict
  from candidates c
  left join v2_students v on v.nm = c.nm and v.grade = c.grade and c.hits = 1
  left join v2.balances b on b.student_id = v.id and b.grade = c.grade
),
target as (
  select student_id, grade, balance
  from plan
  where student_id is not null and last_session_at is not null and verdict = 'ready'
)
select (select count(*) from target)                       as "صفوف اتنقلت",
       (select coalesce(sum(balance), 0) from target)      as "مجموع القديم",
       (select coalesce(sum(b.balance), 0)
          from target t join v2.balances b
            on b.student_id = t.student_id and b.grade = t.grade) as "المجموع في v2",
       (select count(*) from plan
         where verdict not in ('ready', 'duplicate_old'))   as "صفوف ما اتنقلتش",
       (select count(*) from plan where verdict = 'duplicate_old') as "محتاجة اختيارك";

-- ======================================================================
-- ٣) اللي اتنقل بالاسم
-- كل طالب اتكتب، ورصيده القديم، والرصيد اللي بقى في v2.
-- ======================================================================
with latest as (
  select distinct on (s.student_id, s.grade)
         s.student_id, s.grade, s.score, coalesce(s.ended_at, s.received_at) as at
  from game.sessions s
  where s.grade is not null
  order by s.student_id, s.grade, coalesce(s.ended_at, s.received_at) desc
),
points as (
  select a.student_id, a.grade, sum(coalesce(a.points, 0)) as total_points, count(*) as answers
  from game.attempts a
  where a.grade is not null
  group by a.student_id, a.grade
),
grades as (
  select l.student_id, l.grade, l.score, l.at from latest l
  union all
  select st.id, st.grade, null::int, null::timestamptz
  from game.students st
  where st.is_test = false and st.grade is not null
    and not exists (select 1 from latest l where l.student_id = st.id)
),
old as (
  select st.id as old_id, st.device_code, st.nickname, g.grade,
         g.score as balance, g.at as last_session_at,
         p.total_points, p.answers,
         v2.norm_name(coalesce(st.nickname, '')) as nm
  from game.students st
  join grades g on g.student_id = st.id
  left join points p on p.student_id = st.id and p.grade = g.grade
  where st.is_test = false
),
v2_students as (
  select s.id, s.display_name, s.grade, s.student_no, v2.norm_name(s.display_name) as nm
  from v2.students s
  where s.retired_at is null
),
candidates as (
  select o.*,
         (select count(*) from v2_students v where v.nm = o.nm and v.grade = o.grade) as hits,
         (select count(*) from old o2 where o2.nm = o.nm and o2.grade = o.grade) as old_rows
  from old o
),
plan as (
  select c.*,
         v.id as student_id, v.display_name as v2_name, v.student_no as v2_no,
         b.balance as v2_balance, b.revision as v2_revision,
         case
           when c.nm = '' then 'no_name'
           when c.hits = 0 then 'unmatched'
           when c.hits > 1 then 'ambiguous'
           when c.old_rows > 1 then 'duplicate_old'
           when c.balance is null then 'no_sessions'
           when c.balance < 0 then 'negative'
           when c.balance = 0 then 'zero'
           when c.balance > 1000000 then 'suspicious'
           when b.student_id is not null and b.balance = c.balance and c.balance > 0 then 'already'
           when b.student_id is not null and (b.balance > 0 or b.revision > 0) then 'conflict'
           else 'ready'
         end as verdict
  from candidates c
  left join v2_students v on v.nm = c.nm and v.grade = c.grade and c.hits = 1
  left join v2.balances b on b.student_id = v.id and b.grade = c.grade
),
target as (
  select student_id, grade, balance
  from plan
  where student_id is not null and last_session_at is not null and verdict = 'ready'
)
select p.v2_name as "الطالب", t.grade as "الصف", t.balance as "الرصيد القديم",
       b.balance as "الرصيد في v2"
from target t
join plan p on p.student_id = t.student_id and p.grade = t.grade
join v2.balances b on b.student_id = t.student_id and b.grade = t.grade
order by t.grade, p.v2_name;
