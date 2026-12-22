-- ============================================================
-- the-tutor — السيشن الجماعي: نفس الصف بس، ورسالة واضحة
-- ------------------------------------------------------------
-- الثغرة: session_join مكانت بتفحص صف اللاعب، فطالب صف ٣ كان يقدر
-- ينضم لسيشن صف ٥ وياخد أسئلة مش له. الأسئلة مش عدل، والطالب بيتهزأ.
--
-- الرد بقى فيه:
--   error = 'wrong_grade' + session_grade + student_grade  (عشان الشاشة
--   تقول «السيشن ده للصف الخامس، انت في الثالث»)
--   error = 'ended' لما السيشن تكون خلصت أو اتلغت (الكود ما ينفعش بعدها)
--   error = 'already_started' لما تكون بدأت ولسه ما خلصتش
--
-- والباقي زي ما هو: مفيش تغيير في أي دالة تانية.
-- ============================================================

create or replace function v2.session_join(p_token text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student  uuid := v2.auth_student(p_token);
  v_session  v2.quiz_sessions%rowtype;
  v_grade    smallint;
  v_players  integer;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code));
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
  end if;

  -- الصف الأول: أهم من حالة السيشن، لأن الرسالة دي اللي بتفرّق للطالب.
  select grade into v_grade from v2.students where id = v_student;
  if v_session.grade <> v_grade then
    return jsonb_build_object(
      'error', 'wrong_grade',
      'session_grade', v_session.grade,
      'student_grade', v_grade);
  end if;

  if v_session.status in ('finished', 'canceled') then
    return jsonb_build_object('error', 'ended');
  end if;
  if v_session.status <> 'lobby' then
    return jsonb_build_object('error', 'already_started');
  end if;

  select count(*) into v_players from v2.session_players where session_id = v_session.id;
  if v_players >= 30
     and not exists (select 1 from v2.session_players
                     where session_id = v_session.id and student_id = v_student) then
    return jsonb_build_object('error', 'full');
  end if;

  insert into v2.session_players (session_id, student_id, nickname)
  select v_session.id, s.id, s.display_name from v2.students s where s.id = v_student
  on conflict do nothing;

  return jsonb_build_object('code', v_session.code,
                            'session_id', v_session.id, 'status', v_session.status,
                            'question_count', v_session.question_count,
                            'duration_seconds', v_session.duration_seconds);
end;
$$;

grant execute on function v2.session_join(text, text) to anon, authenticated;
