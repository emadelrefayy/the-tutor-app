-- تقاعد حساب الاختبار اللي دخل بالغلط (test في أولى) — retired_at مش delete.
--
-- محصور: الصف الأول + الاسم test بعد التنضيف. مفيش أي طالب تاني بيتلمس.
-- v2.students مفيهوش عمود لكود الجهاز، فالحصر بالصف والاسم، والجملة نفسها
-- بتطبع اللي اتقاعد بالظبط (returning) عشان تشوفه بعينك قبل ما تكمل.
-- التقاعد reversible: تحت في آخر الملف جملة الرجوع، متعلّقة بـ--.

-- ١) تقاعد الحساب التجريبي
update v2.students
   set retired_at = now()
 where retired_at is null
   and grade = 1
   and v2.norm_name(lower(btrim(display_name))) = v2.norm_name('test')
returning id as "المعرّف", display_name as "الاسم", grade as "الصف",
          student_no as "الرقم", retired_at as "اتقاعد";

-- ٢) التحقّق: كام طالب نشط في كل صف بعد التقاعد
select grade as "الصف", count(*) as "طلبة نشطين",
       min(student_no) as "أول رقم", max(student_no) as "آخر رقم"
from v2.students
where retired_at is null
group by grade
order by grade;

-- ٣) الرجوع لو اتقاعد بالغلط: شيل علامة -- من الجملتين دول وشغّلهم
-- update v2.students
--    set retired_at = null
--  where grade = 1
--    and v2.norm_name(lower(btrim(display_name))) = v2.norm_name('test');
