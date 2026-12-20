-- إنشاء طلبة v2 من اللعبة القديمة — بيكتب في v2.students وأسرار الدخول وصف الرصيد الفاضي.

-- الهوية: الاسم + الصف. الاسم بيتوحّد بنفس دالة v2 (تشكيل، همزات، مسافات).
-- is_test = true مش طالب. اللي مالوش اسم بيتساب. الاسم المتكرر في نفس الصف
-- ما بيتنقلش ولا بيتدمج: بيتطبع في قايمة وإماد هو اللي يقرر.


-- كل جملة تحت بتشتغل لوحدها. مفيش جدول مؤقت ولا اعتماد على جملة
-- قبلها، فالملف بيتلصق ويتنفّذ زي ما هو في أي SQL editor.

-- ======================================================================
-- ١) إنشاء الطلبة
-- بيدخل الطلبة اللي اسمهم فريد في صفهم ومش موجودين في v2. الأسماء المتكررة واللي من غير اسم مش بتتنقل. بيتشغّل أكتر من مرة بأمان: اللي اتنقل قبل كده مش بيتنقل تاني.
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
returning display_name as "الاسم", grade as "الصف", student_no as "الرقم";

-- ======================================================================
-- ٢) أسرار الدخول
-- كل طالب جديد محتاج صف في student_secrets (الرقم السري بيتحط أول دخول). اللي ليه صف مش بيتلمس.
-- ======================================================================
insert into v2.student_secrets (student_id)
select s.id
from v2.students s
where s.retired_at is null
  and not exists (select 1 from v2.student_secrets x where x.student_id = s.id);

-- ======================================================================
-- ٣) صف رصيد فاضي
-- صف رصيد بصفر لكل طالب، زي اللي teacher_add_student بيعمله. الرصيد القديم بعد كده بيتكتب فوقه في ملف الأرصدة.
-- ======================================================================
insert into v2.balances (student_id, grade, balance)
select s.id, s.grade, 0
from v2.students s
where s.retired_at is null
  and not exists (select 1 from v2.balances b
                   where b.student_id = s.id and b.grade = s.grade);

-- ======================================================================
-- ٤) التحقّق
-- الطلبة اللي في v2 بعد الإنشاء، مقسّمين على الصفوف.
-- ======================================================================
select grade as "الصف", count(*) as "طلبة",
       min(student_no) as "أول رقم", max(student_no) as "آخر رقم"
from v2.students
where retired_at is null
group by grade
order by grade;
