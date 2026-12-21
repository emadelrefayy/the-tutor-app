-- ---------------------------------------------------------------------------
-- التلميحات بمستويات، زي اللعبة القديمة بالظبط.
--
-- من كود `app.js`: MAX_HINTS = 2، والتلميح الأول مجاني والتاني بيخصم
-- HINT_COST = 5 من الحصالة، ولو الحصالة أقل من ٥ التاني مش متاح. وتلميحات
-- السلم اتنين مجانيين للجولة كلها (السلم مابيخصمش على التلميح خالص).
--
-- الطريقة: التطبيق بيبعت **عدد** التلميحات اللي اتفتحت على السؤال (٠/١/٢)،
-- والسيرفر بيحسب الخصم بنفسه من العدد ده. مفيش أي رقم نقاط جاي من الموبايل.
--
-- عمود `hints_used` على المحاولة بيسجل العدد (مش بس «استخدم تلميح»)، عشان
-- تقرير التلميحات المجانية والمدفوعة يبقى ممكن بعد كده من غير ما نعيد الجرد.
-- ---------------------------------------------------------------------------

alter table v2.attempts add column if not exists hints_used smallint not null default 0;

-- الأبواب القديمة بتتشال قبل ما الجديدة تتعمل، عشان ما يبقاش فيه نسختين من
-- نفس الدالة السيرفر يختار بينهم.
drop function if exists v2.submit_attempt(text, text, integer, boolean, timestamptz);
drop function if exists v2.submit_attempt(text, text, integer, boolean);
drop function if exists v2.submit_written_attempt(text, text, text, boolean, timestamptz);
drop function if exists v2.submit_written_attempt(text, text, text, boolean);
drop function if exists v2.record_answer(text, text, integer, text, boolean, timestamptz);

create or replace function v2.record_answer(
  p_token        text,
  p_question_id  text,
  p_chosen_index integer,
  p_written_answer text,
  p_hints_used   integer default 0,
  p_client_answered_at timestamptz default null
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student    uuid := v2.auth_student(p_token);
  v_student_grade smallint;
  v_question   v2.questions%rowtype;
  v_pack       uuid;
  v_day        date := v2.game_day();
  v_week       date := v2.game_week_start();
  v_correct    boolean;
  v_base       integer;
  v_points     integer;
  v_scored     integer;
  v_cap        integer := v2.setting_int('daily_scored_cap', 20);
  v_hint_cost  integer := v2.setting_int('hint_cost', 5);
  v_capped     boolean := false;
  v_existing   v2.attempts%rowtype;
  v_id         uuid;
begin
  select grade into v_student_grade from v2.students where id = v_student;
  if v_student_grade is null then
    raise exception 'unauthenticated' using errcode = 'P0001';
  end if;

  -- Only questions from the live pack, and only for the student's own grade.
  select p.id into v_pack from v2.content_packs p where p.is_active limit 1;
  if v_pack is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  select * into v_question
  from v2.questions q
  where q.id = p_question_id and q.pack_id = v_pack;

  if v_question.id is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_question.grade <> v_student_grade then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_question.kind = 'written' then
    if btrim(coalesce(p_written_answer, '')) = '' then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
  elsif p_chosen_index is null or p_chosen_index < 0
     or p_chosen_index >= jsonb_array_length(v_question.options) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  -- Already answered today: answer with what stands, score nothing more.
  select * into v_existing
  from v2.attempts a
  where a.student_id = v_student and a.question_id = p_question_id and a.day = v_day;

  if v_existing.id is not null then
    return jsonb_build_object(
      'attempt_id', v_existing.id,
      'correct', v_existing.correct,
      'points', 0,
      'duplicate', true,
      'capped', v_existing.capped,
      'day', v_day,
      'week_start', v_week
    );
  end if;

  -- A written answer is judged here, on the server, from the accepted answers
  -- that came with the question. A phone never decides that it was right.
  if v_question.kind = 'written' then
    v_correct := v2.written_answer_matches(v_question.accepted_answers,
                                           p_written_answer);
  else
    v_correct := (p_chosen_index = v_question.correct_index);
  end if;

  v_base := case v_question.difficulty
              when 1 then v2.setting_int('points_easy', 10)
              when 2 then v2.setting_int('points_medium', 15)
              else v2.setting_int('points_hard', 20)
            end;

  select count(*) into v_scored
  from v2.attempts a
  where a.student_id = v_student and a.day = v_day and a.counted;

  if not v_correct then
    v_points := 0;
  elsif v_scored >= v_cap then
    v_points := 0;
    v_capped := true;
  else
    -- التلميح الأول مجاني، والتاني بس هو اللي بيخصم. السيرفر بيقرا العدد
    -- اللي وصله ويحسب بنفسه، مش بياخد أي رقم نقاط من الموبايل.
    v_points := greatest(0, v_base - (case when coalesce(p_hints_used, 0) >= 2 then v_hint_cost else 0 end));
  end if;

  insert into v2.attempts (
    student_id, question_id, grade, subject_id, difficulty, chosen_index,
    written_answer, correct, hint_used, hints_used, points, counted, capped,
    client_answered_at, day, week_start
  ) values (
    v_student, p_question_id, v_question.grade, v_question.subject_id, v_question.difficulty,
    p_chosen_index::smallint, nullif(btrim(coalesce(p_written_answer, '')), ''),
    v_correct, coalesce(p_hints_used, 0) > 0, coalesce(p_hints_used, 0), v_points,
    (v_points > 0), v_capped, p_client_answered_at, v_day, v_week
  )
  returning id into v_id;

  insert into v2.attendance as att (student_id, day, answered, correct)
  values (v_student, v_day, 1, case when v_correct then 1 else 0 end)
  on conflict (student_id, day) do update
    set answered = att.answered + 1,
        correct  = att.correct + case when v_correct then 1 else 0 end;

  return jsonb_build_object(
    'attempt_id', v_id,
    'correct', v_correct,
    'points', v_points,
    'duplicate', false,
    'capped', v_capped,
    'day', v_day,
    'week_start', v_week
  );
end;
$$;

-- البابين: اختيار من متعدد، ومكتوب. الاتنين بيدخلوا من نفس الجسم.
create or replace function v2.submit_attempt(
  p_token        text,
  p_question_id  text,
  p_chosen_index integer,
  p_hints_used   integer default 0,
  p_client_answered_at timestamptz default null
)
returns jsonb
language sql
security definer
set search_path = v2, extensions
as $$
  select v2.record_answer(p_token, p_question_id, p_chosen_index, null,
                          p_hints_used, p_client_answered_at);
$$;

create or replace function v2.submit_written_attempt(
  p_token        text,
  p_question_id  text,
  p_answer       text,
  p_hints_used   integer default 0,
  p_client_answered_at timestamptz default null
)
returns jsonb
language sql
security definer
set search_path = v2, extensions
as $$
  select v2.record_answer(p_token, p_question_id, null, p_answer,
                          p_hints_used, p_client_answered_at);
$$;

grant execute on function v2.submit_attempt(text, text, integer, integer, timestamptz) to anon, authenticated;
grant execute on function v2.submit_written_attempt(text, text, text, integer, timestamptz) to anon, authenticated;

-- الجسم والمطابق جوه السيرفر: مفيش حد بيوصلهم غير من البابين.
revoke all on function v2.record_answer(text, text, integer, text, integer, timestamptz) from public;
