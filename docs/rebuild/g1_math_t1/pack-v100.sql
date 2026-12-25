-- تفعيل v100 ورجوعها — نسخة SQL للمراجعة أو للتنفيذ من محرّر Supabase.
-- الترتيب مهم: قاعدة البيانات بتسمح بباقة نشطة واحدة بس (content_packs_one_active_idx).

-- ===== تفعيل v100 =====
-- ١) v99 توقف عن النشاط (الطلبة بياخدوا الباكدج المدمج في التطبيق في اللحظة دي)
update v2.content_packs set is_active = false where version = 99;
-- ٢) صفوف v99 تنتقل لـv100 في جملة واحدة (atomic)
update v2.questions q
   set pack_id = (select id from v2.content_packs where version = 100)
 where q.pack_id = (select id from v2.content_packs where version = 99);
-- ٣) v100 تبقى النشطة
update v2.content_packs set is_active = true where version = 100;
-- ٤) التأكد
select (select version from v2.content_packs where is_active) as active_version,
       (select count(*) from v2.questions q join v2.content_packs p on p.id = q.pack_id
         where p.is_active) as active_questions;

-- ===== رجوع كامل =====
-- ١) v100 توقف
update v2.content_packs set is_active = false where version = 100;
-- ٢) الصفوف القديمة ترجع لـv99 (الـ٩٦ الجداد بيفضلوا في v100)
update v2.questions q
   set pack_id = (select id from v2.content_packs where version = 99)
 where q.pack_id = (select id from v2.content_packs where version = 100)
   and q.id not like 'A-G1-M-T1-%'
   and q.id not like 'B-G1-M-T2-%';
-- ٣) v99 ترجع نشطة
update v2.content_packs set is_active = true where version = 99;
