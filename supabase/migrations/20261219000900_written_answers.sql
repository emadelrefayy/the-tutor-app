-- Written questions, and one scoring path for both kinds.
--
-- A fill-in question is answered by typing, so the answer has to be judged
-- somewhere. It is judged here, on the server, against the accepted answers
-- that travelled with the question: a phone can say what the student wrote,
-- and cannot say whether it was right. Points are still created in one place.
--
-- The matching rules are deliberately in one small function
-- (v2.normalise_written), so they can be settled later without touching the
-- bank, the app, or the scoring.

-- A written answer has no option index to store, so the column allows null.
alter table v2.attempts alter column chosen_index drop not null;
alter table v2.attempts add column if not exists written_answer text;

-- Comparing text the way a teacher would: ignore case, extra spaces,
-- diacritics and tatweel, and treat the alef and the taa marbuta forms as the
-- same letter, and Arabic-Indic digits as digits.
--
-- PROVISIONAL: these rules are the ones I could justify from the data. The
-- audit of the live game's comparison will settle them, and only this function
-- changes when it does.
create or replace function v2.normalise_written(p_text text)
returns text
language sql
immutable
set search_path = v2, extensions
as $$
  select btrim(
           regexp_replace(
             regexp_replace(
               translate(lower(coalesce(p_text, '')),
                         'أإآٱىة٠١٢٣٤٥٦٧٨٩',
                         'اااايه0123456789'),
               U&'[\064B-\0652\0670\0640]', '', 'g'
             ),
             '\s+', ' ', 'g'
           )
         );
$$;

create or replace function v2.written_answer_matches(p_accepted jsonb, p_answer text)
returns boolean
language sql
immutable
set search_path = v2, extensions
as $$
  select coalesce(v2.normalise_written(p_answer), '') <> ''
     and exists (
       select 1
         from jsonb_array_elements_text(coalesce(p_accepted, '[]'::jsonb)) as a(value)
        where v2.normalise_written(a.value) = v2.normalise_written(p_answer)
     );
$$;

-- One body scores both kinds. The two functions below are the only doors in,
-- so a choice answer and a written answer cannot drift into two scoring rules.

create or replace function v2.record_answer(
  p_token        text,
  p_question_id  text,
  p_chosen_index integer,
  p_written_answer text,
  p_hint_used    boolean default false,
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
    v_points := greatest(0, v_base - (case when coalesce(p_hint_used, false) then v_hint_cost else 0 end));
  end if;

  insert into v2.attempts (
    student_id, question_id, grade, subject_id, difficulty, chosen_index,
    written_answer, correct, hint_used, points, counted, capped,
    client_answered_at, day, week_start
  ) values (
    v_student, p_question_id, v_question.grade, v_question.subject_id, v_question.difficulty,
    p_chosen_index::smallint, nullif(btrim(coalesce(p_written_answer, '')), ''),
    v_correct, coalesce(p_hint_used, false), v_points,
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


-- The two doors.
create or replace function v2.submit_attempt(
  p_token        text,
  p_question_id  text,
  p_chosen_index integer,
  p_hint_used    boolean default false,
  p_client_answered_at timestamptz default null
)
returns jsonb
language sql
security definer
set search_path = v2, extensions
as $$
  select v2.record_answer(p_token, p_question_id, p_chosen_index, null,
                          p_hint_used, p_client_answered_at);
$$;

create or replace function v2.submit_written_attempt(
  p_token        text,
  p_question_id  text,
  p_answer       text,
  p_hint_used    boolean default false,
  p_client_answered_at timestamptz default null
)
returns jsonb
language sql
security definer
set search_path = v2, extensions
as $$
  select v2.record_answer(p_token, p_question_id, null, p_answer,
                          p_hint_used, p_client_answered_at);
$$;

grant execute on function v2.submit_attempt(text, text, integer, boolean, timestamptz) to anon, authenticated;
grant execute on function v2.submit_written_attempt(text, text, text, boolean, timestamptz) to anon, authenticated;

-- The scoring body and the matcher are internal: nothing reaches them but the
-- two doors above.
revoke all on function v2.record_answer(text, text, integer, text, boolean, timestamptz) from public;
revoke all on function v2.normalise_written(text) from public;
revoke all on function v2.written_answer_matches(jsonb, text) from public;
