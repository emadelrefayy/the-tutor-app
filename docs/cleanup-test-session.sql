-- مسح تجربة السيشن بس. مفيش أي حذف واسع، ومفيش truncate.
--
-- اللي هيتحذف بالظبط:
--   الطالبين التجريبيين TEST_SESSION_A (900001) و TEST_SESSION_B (900002)
--   والسيشنين EFTCBR و ZHBYWC وكل صفوفهم.
--
-- كل أمر حذف له شرط where بالـid الصريح. الأوامر مرتبة من الابن للأب
-- عشان المفاتيح الأجنبية.

begin;

-- ١) الإجابات (٣ صفوف)
delete from v2.session_answers
 where session_id in (
   'f58d3c6f-158e-4c79-be2a-24f07a06c70e',  -- EFTCBR
   '720bc6e6-009a-4a45-9b98-7aec2a1721ce'   -- ZHBYWC
 );

-- ٢) أسئلة السيشنين (٢٠ صف)
delete from v2.session_questions
 where session_id in (
   'f58d3c6f-158e-4c79-be2a-24f07a06c70e',
   '720bc6e6-009a-4a45-9b98-7aec2a1721ce'
 );

-- ٣) اللاعبين (٣ صفوف)
delete from v2.session_players
 where session_id in (
   'f58d3c6f-158e-4c79-be2a-24f07a06c70e',
   '720bc6e6-009a-4a45-9b98-7aec2a1721ce'
 );

-- ٤) رصيد نقاط السيشن للطالبين (٢ صف)
delete from v2.session_points
 where student_id in (
   '8ab53bfe-86bb-49c4-8295-33aafe571aab',  -- TEST_SESSION_A
   '23fa628e-0fbe-42eb-9e95-22ddf52fb5b0'   -- TEST_SESSION_B
 );

-- ٥) السيشنين — الريماتش الأول (لأنه بيشاور على الأصلية)
delete from v2.quiz_sessions
 where id = '720bc6e6-009a-4a45-9b98-7aec2a1721ce';  -- ZHBYWC

delete from v2.quiz_sessions
 where id = 'f58d3c6f-158e-4c79-be2a-24f07a06c70e';  -- EFTCBR

-- ٦) جلسات الدخول بتاعتهم (٢ صف)
delete from v2.login_sessions
 where student_id in (
   '8ab53bfe-86bb-49c4-8295-33aafe571aab',
   '23fa628e-0fbe-42eb-9e95-22ddf52fb5b0'
 );

-- ٧) الطالبين التجريبيين نفسهم (٢ صف) — بالرقم كمان للتأكيد
delete from v2.students
 where id in (
   '8ab53bfe-86bb-49c4-8295-33aafe571aab',
   '23fa628e-0fbe-42eb-9e95-22ddf52fb5b0'
 )
   and student_no in (900001, 900002);

commit;

-- ===== تأكيد: كل الأرقام دي لازم تطلع ٠ =====
select 'students' as table_name, count(*) from v2.students
 where student_no in (900001, 900002)
union all
select 'quiz_sessions', count(*) from v2.quiz_sessions
 where id in ('f58d3c6f-158e-4c79-be2a-24f07a06c70e',
              '720bc6e6-009a-4a45-9b98-7aec2a1721ce')
union all
select 'session_players', count(*) from v2.session_players
 where student_id in ('8ab53bfe-86bb-49c4-8295-33aafe571aab',
                      '23fa628e-0fbe-42eb-9e95-22ddf52fb5b0')
union all
select 'session_answers', count(*) from v2.session_answers
 where student_id in ('8ab53bfe-86bb-49c4-8295-33aafe571aab',
                      '23fa628e-0fbe-42eb-9e95-22ddf52fb5b0')
union all
select 'session_points', count(*) from v2.session_points
 where student_id in ('8ab53bfe-86bb-49c4-8295-33aafe571aab',
                      '23fa628e-0fbe-42eb-9e95-22ddf52fb5b0')
union all
select 'login_sessions', count(*) from v2.login_sessions
 where student_id in ('8ab53bfe-86bb-49c4-8295-33aafe571aab',
                      '23fa628e-0fbe-42eb-9e95-22ddf52fb5b0');

-- وكمان: إجمالي الطلبة لازم يفضل زي ما هو ناقص ٢ (كان ٣٣، يبقى ٣١).
select count(*) as total_students from v2.students;
