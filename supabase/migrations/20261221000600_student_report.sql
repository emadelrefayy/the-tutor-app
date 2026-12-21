-- ---------------------------------------------------------------------------
-- تقرير الأداء للطالب: الإجمالي، كل مادة لوحدها، والدروس اللي محتاجة مراجعة.
--
-- كله من `v2.attempts` — نفس دفتر النقاط اللي السيرفر بيكتبه بنفسه، فالأرقام
-- هنا هي نفس الأرقام اللي النقاط اتحسبت منها. مفيش أي حساب على الموبايل.
--
-- الملف ده قراية بس: مابيغيرش أي صف ولا أي نقطة.
-- ---------------------------------------------------------------------------

create or replace function v2.student_report(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_overall jsonb;
  v_subjects jsonb;
  v_lessons jsonb;
begin
  if v_student is null then
    raise exception 'unauthenticated' using errcode = 'P0001';
  end if;

  select jsonb_build_object(
           'answered', count(*),
           'correct',  count(*) filter (where a.correct),
           'accuracy', case when count(*) = 0 then 0
                            else round(100.0 * count(*) filter (where a.correct) / count(*))::int
                       end,
           'points',   coalesce(sum(a.points), 0),
           'hints_free', count(*) filter (where a.hints_used = 1),
           'hints_paid', count(*) filter (where a.hints_used >= 2),
           'days',      count(distinct a.day)
         )
    into v_overall
    from v2.attempts a
   where a.student_id = v_student;

  select coalesce(jsonb_agg(row order by row ->> 'subject_id'), '[]'::jsonb)
    into v_subjects
    from (
      select jsonb_build_object(
               'subject_id', a.subject_id,
               'answered', count(*),
               'correct',  count(*) filter (where a.correct),
               'accuracy', case when count(*) = 0 then 0
                                else round(100.0 * count(*) filter (where a.correct) / count(*))::int
                           end
             ) as row
        from v2.attempts a
       where a.student_id = v_student
       group by a.subject_id
    ) rows;

  -- الدروس اللي فيها أخطاء، الأكتر أخطاءً الأول.
  select coalesce(jsonb_agg(row order by (row ->> 'wrong')::int desc), '[]'::jsonb)
    into v_lessons
    from (
      select jsonb_build_object(
               'subject_id', q.subject_id,
               'unit', q.unit,
               'lesson', q.lesson,
               'wrong', count(*)
             ) as row
        from v2.attempts a
        join v2.questions q on q.id = a.question_id
       where a.student_id = v_student and not a.correct
       group by q.subject_id, q.unit, q.lesson
       order by count(*) desc
       limit 20
    ) rows;

  return jsonb_build_object(
    'overall', v_overall,
    'subjects', v_subjects,
    'lessons', v_lessons
  );
end;
$$;

grant execute on function v2.student_report(text) to anon, authenticated;
