-- أشكال متكافئة: خيارين في نفس السؤال الاتنين صح رياضيًا (شكل مختصر وشكل
-- غير مختصر). التصحيح بقى يقبل الاتنين من غير حذف خيار ومن غير تغيير النص.
-- العمود بيحمل فهارس الخيارات المقبولة؛ والصح الأساسي (correct_index) بيفضل زي ما هو.

alter table v2.questions
  add column if not exists accepted_indices smallint[];

comment on column v2.questions.accepted_indices is
  'فهارس الخيارات اللي تتحسب صح كمان (أشكال متكافئة لنفس القيمة). الصف الأساسي لسه correct_index.';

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
    v_correct := (p_chosen_index = any(coalesce(v_question.accepted_indices,
                                                   array[v_question.correct_index])));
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

create or replace function v2.session_answer(
  p_token    text,
  p_code     text,
  p_position integer,
  p_chosen   integer
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_session v2.quiz_sessions%rowtype;
  v_question v2.questions%rowtype;
  v_correct boolean;
  v_exists  boolean;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code));
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
  end if;
  if v_session.status <> 'running' or v_session.ends_at is null or now() > v_session.ends_at then
    return jsonb_build_object('error', 'closed');
  end if;

  select exists (select 1 from v2.session_answers
                 where session_id = v_session.id and student_id = v_student
                   and position = p_position)
    into v_exists;
  if v_exists then
    return jsonb_build_object('error', 'already_answered');
  end if;

  select q.* into v_question
  from v2.session_questions sq
  join v2.questions q on q.id = sq.question_id
  where sq.session_id = v_session.id and sq.position = p_position;
  if v_question.id is null then
    return jsonb_build_object('error', 'no_question');
  end if;

  v_correct := (p_chosen = any(coalesce(v_question.accepted_indices,
                                          array[v_question.correct_index])));

  insert into v2.session_answers (session_id, student_id, position, chosen_index, is_correct)
  values (v_session.id, v_student, p_position, p_chosen, v_correct);

  update v2.session_players
     set answered_count = answered_count + 1,
         correct_count = correct_count + case when v_correct then 1 else 0 end,
         score = score + case when v_correct then 10 else 0 end,
         last_answer_at = now()
   where session_id = v_session.id and student_id = v_student;

  return jsonb_build_object('correct', v_correct);
end;
$$;

create or replace function v2.content_pack(
  p_token          text,
  p_schema_version integer default 1,
  p_grade          integer default null
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_pack    v2.content_packs%rowtype;
  v_grade   integer;
begin
  -- The grade is the student's own unless a caller names one, and a caller can
  -- never ask for a grade the student is not in: the answer would be another
  -- child's questions.
  select s.grade into v_grade from v2.students s where s.id = v_student;
  if p_grade is not null and p_grade <> v_grade then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  select * into v_pack
  from v2.content_packs
  where is_active
  limit 1;

  if v_pack.id is null then
    return null;
  end if;

  if v_pack.schema_version > p_schema_version then
    return null;
  end if;

  return jsonb_build_object(
    'version', v_pack.version,
    'label', v_pack.label,
    'schema_version', v_pack.schema_version,
    'published_at', v_pack.published_at,
    'grade', v_grade,
    'subjects', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', s.id, 'name', s.name, 'character_id', s.character_id
      ) order by s.id)
      from v2.subjects s
    ), '[]'::jsonb),
    'questions', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', q.id,
        'subject_id', q.subject_id,
        'grade', q.grade,
        'term', q.term,
        'unit', q.unit,
        'lesson', q.lesson,
        'difficulty', q.difficulty,
        'prompt', q.prompt,
        'options', q.options,
        'correct_index', q.correct_index,
        'accepted_indices', q.accepted_indices,
        'kind', q.kind,
        'accepted_answers', q.accepted_answers,
        'lang', q.lang,
        'explanation', q.explanation,
        'image_path', q.image_path
      ) order by q.id)
      from v2.questions q
      where q.pack_id = v_pack.id
        and q.grade = v_grade
    ), '[]'::jsonb),
    'characters', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', c.id,
        'name', c.name,
        'subject', c.subject,
        'personality', c.personality,
        'art', c.art,
        'animations', c.animations
      ) order by c.id)
      from v2.characters c
    ), '[]'::jsonb)
  );
end;
$$;

-- ------------------------------------------------------- بيانات الـ٤٥ ----
update v2.questions set accepted_indices = array[1,2] where id = 'g4-math-u1-q041';
update v2.questions set accepted_indices = array[1,2] where id = 'g4-math-u1-q042';
update v2.questions set accepted_indices = array[0,1,2] where id = 'g4-math-u1-q043';
update v2.questions set accepted_indices = array[1,2] where id = 'g4-math-u1-q055';
update v2.questions set accepted_indices = array[1,2] where id = 'g4-math-u1-q057';
update v2.questions set accepted_indices = array[2,3] where id = 'g4-math-u1-q059';
update v2.questions set accepted_indices = array[0,1,2] where id = 'g4-math-u1-q060';
update v2.questions set accepted_indices = array[0,2] where id = 'g4-math-u1-q158';
update v2.questions set accepted_indices = array[0,2] where id = 'g4-math-u2-q229';
update v2.questions set accepted_indices = array[0,3] where id = 'g5-math-u7-q023';
update v2.questions set accepted_indices = array[0,3] where id = 'g5-math-u7-q028';
update v2.questions set accepted_indices = array[0,2] where id = 'g5-math-u7-q029';
update v2.questions set accepted_indices = array[1,2] where id = 'g5-math-u7-q045';
update v2.questions set accepted_indices = array[1,3] where id = 'g5-math-u8-q008';
update v2.questions set accepted_indices = array[0,3] where id = 'g5-math-u8-q013';
update v2.questions set accepted_indices = array[1,2] where id = 'g5-math-u8-q014';
update v2.questions set accepted_indices = array[1,3] where id = 'g5-math-u8-q018';
update v2.questions set accepted_indices = array[0,2] where id = 'g5-math-u8-q043';
update v2.questions set accepted_indices = array[2,3] where id = 'g5-math-u8-q044';
update v2.questions set accepted_indices = array[1,3] where id = 'g5-math-u8-q045';
update v2.questions set accepted_indices = array[0,2] where id = 'g5-math-u8-q047';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u8-q049';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u8-q065';
update v2.questions set accepted_indices = array[1,2] where id = 'g5-math-u8-q067';
update v2.questions set accepted_indices = array[1,2] where id = 'g5-math-u8-q070';
update v2.questions set accepted_indices = array[1,2] where id = 'g5-math-u8-q072';
update v2.questions set accepted_indices = array[1,3] where id = 'g5-math-u8-q081';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u8-q082';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u8-q083';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u8-q084';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u8-q086';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u8-q087';
update v2.questions set accepted_indices = array[0,1,2] where id = 'g5-math-u8-q088';
update v2.questions set accepted_indices = array[0,3] where id = 'g5-math-u9-q004';
update v2.questions set accepted_indices = array[0,3] where id = 'g5-math-u9-q007';
update v2.questions set accepted_indices = array[0,2] where id = 'g5-math-u9-q014';
update v2.questions set accepted_indices = array[2,3] where id = 'g5-math-u9-q016';
update v2.questions set accepted_indices = array[1,2] where id = 'g5-math-u9-q018';
update v2.questions set accepted_indices = array[1,3] where id = 'g5-math-u9-q020';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u9-q031';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u9-q033';
update v2.questions set accepted_indices = array[1,2] where id = 'g5-math-u9-q038';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u9-q039';
update v2.questions set accepted_indices = array[0,1] where id = 'g5-math-u9-q063';
update v2.questions set accepted_indices = array[2,3] where id = 'G6T1-MATH-AR-049';
