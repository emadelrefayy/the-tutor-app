-- دوال السيشن (RPC). التطبيق مش بيلمس الجداول مباشرة.
-- التصميم في docs/sessions-design.md، والجداول في 20261222000300_quiz_sessions.sql.

-- مدة السيشن من عدد الأسئلة (١٥ ثانية للسؤال تقريبًا، بحد أدنى دقيقة).
create or replace function v2.session_duration_seconds(p_count integer)
returns integer
language sql
immutable
as $$
  select case p_count
           when 10 then 180
           when 15 then 240
           when 20 then 300
           when 30 then 480
           when 40 then 600
           when 50 then 720
           else greatest(60, (ceil(p_count * 15 / 60.0) * 60)::integer)
         end;
$$;

-- كود ٦ حروف من أبجدية من غير الحروف اللي بتتلخبط (I/O/P/U).
create or replace function v2.session_new_code()
returns text
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_alphabet constant text := 'ABCDEFGHJKLMNQRSTVWXYZ';
  v_code     text;
  v_tries    integer := 0;
begin
  loop
    v_code := '';
    for i in 1..6 loop
      v_code := v_code || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1);
    end loop;
    v_tries := v_tries + 1;
    exit when not exists (select 1 from v2.quiz_sessions where code = v_code);
    if v_tries > 20 then
      raise exception 'could not allocate a session code';
    end if;
  end loop;
  return v_code;
end;
$$;

-- إنشاء سيشن. الأسئلة بتتختار وتتخزن هنا (وقت الإنشاء، مش وقت اللعب).
-- التوزيع على الدروس بالدور: سؤال من كل درس، وبعدين دورة تانية، وهكذا.
create or replace function v2.session_create(
  p_token   text,
  p_subject text    default null,
  p_count   integer default 10,
  p_source  uuid    default null
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_grade   smallint;
  v_pack    uuid;
  v_session uuid;
  v_code    text;
  v_duration integer;
  v_ids     text[];
begin
  if p_count is null or p_count < 10 or p_count > 50 then
    raise exception 'question count must be between 10 and 50';
  end if;

  select grade into v_grade from v2.students where id = v_student;

  select id into v_pack from v2.content_packs where is_active limit 1;
  if v_pack is null then
    raise exception 'no active content pack';
  end if;

  v_duration := v2.session_duration_seconds(p_count);
  v_code := v2.session_new_code();

  insert into v2.quiz_sessions (code, host_student, grade, subject_key, question_count,
                                duration_seconds, source_session)
  values (v_code, v_student, v_grade, p_subject, p_count, v_duration, p_source)
  returning id into v_session;

  if p_source is not null then
    -- ريماتش: نفس الأسئلة بنفس الترتيب.
    insert into v2.session_questions (session_id, position, question_id)
    select v_session, position, question_id
    from v2.session_questions
    where session_id = p_source
    order by position
    limit p_count;
  else
    with candidates as (
      select q.id,
             coalesce(q.unit, '') || ' / ' || coalesce(q.lesson, '') as lesson_key
      from v2.questions q
      where q.pack_id = v_pack
        and q.grade = v_grade
        and (p_subject is null or q.subject_id = p_subject)
        and not (v_grade = 1 and q.kind = 'written')
    ),
    ranked as (
      select id, row_number() over (partition by lesson_key order by random()) as rn
      from candidates
    )
    select array_agg(id order by rn, random())
    into v_ids
    from (select id, rn from ranked order by rn, random() limit p_count) picked;

    if v_ids is null then
      raise exception 'no questions available for this grade and subject';
    end if;

    insert into v2.session_questions (session_id, position, question_id)
    select v_session, ord, qid
    from unnest(v_ids) with ordinality as t(qid, ord);
  end if;

  insert into v2.session_players (session_id, student_id, nickname)
  select v_session, s.id, s.display_name from v2.students s where s.id = v_student
  on conflict do nothing;

  return jsonb_build_object(
    'code', v_code,
    'session_id', v_session,
    'question_count', (select count(*) from v2.session_questions where session_id = v_session),
    'duration_seconds', v_duration,
    'status', 'lobby'
  );
end;
$$;

-- الانضمام بالكود. ممنوع بعد البدء (الأسئلة والتايمر واحد للكل).
create or replace function v2.session_join(p_token text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_session v2.quiz_sessions%rowtype;
  v_players integer;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code));
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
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

  -- الكود بيرجع هنا كمان: التطبيق بيعتمد عليه في كل نداء بعده.
  return jsonb_build_object('code', v_session.code,
                            'session_id', v_session.id, 'status', v_session.status,
                            'question_count', v_session.question_count,
                            'duration_seconds', v_session.duration_seconds);
end;
$$;

-- غرفة الانتظار: الأسماء والحالة.
create or replace function v2.session_lobby(p_token text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_session v2.quiz_sessions%rowtype;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code));
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
  end if;

  return jsonb_build_object(
    'code', v_session.code,
    'status', v_session.status,
    'is_host', v_session.host_student = v_student,
    'question_count', v_session.question_count,
    'duration_seconds', v_session.duration_seconds,
    'players', coalesce((
      select jsonb_agg(jsonb_build_object('name', p.nickname, 'joined_at', p.joined_at)
                       order by p.joined_at)
      from v2.session_players p where p.session_id = v_session.id), '[]'::jsonb)
  );
end;
$$;

-- البدء: صاحب السيشن بس، وكل اللاعبين بياخدوا نفس اللحظة.
create or replace function v2.session_start(p_token text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_session v2.quiz_sessions%rowtype;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code)) for update;
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
  end if;
  if v_session.host_student <> v_student then
    return jsonb_build_object('error', 'not_host');
  end if;
  if v_session.status = 'running' then
    return jsonb_build_object('started_at', v_session.started_at, 'ends_at', v_session.ends_at);
  end if;
  if v_session.status <> 'lobby' then
    return jsonb_build_object('error', 'not_in_lobby');
  end if;

  update v2.quiz_sessions
     set status = 'running',
         started_at = now(),
         ends_at = now() + make_interval(secs => v_session.duration_seconds)
   where id = v_session.id
   returning * into v_session;

  return jsonb_build_object('started_at', v_session.started_at, 'ends_at', v_session.ends_at);
end;
$$;

-- حالة السيشن للاعب: الأسئلة (من غير الإجابة الصح) والباقي من الوقت.
create or replace function v2.session_state(p_token text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_session v2.quiz_sessions%rowtype;
  v_me v2.session_players%rowtype;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code));
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
  end if;

  select * into v_me from v2.session_players
   where session_id = v_session.id and student_id = v_student;

  return jsonb_build_object(
    'code', v_session.code,
    'status', v_session.status,
    'ends_at', v_session.ends_at,
    'seconds_left', greatest(0, extract(epoch from (coalesce(v_session.ends_at, now()) - now()))::int),
    'question_count', v_session.question_count,
    'is_host', v_session.host_student = v_student,
    'my_score', coalesce(v_me.score, 0),
    'my_correct', coalesce(v_me.correct_count, 0),
    'my_answered', coalesce(v_me.answered_count, 0),
    'questions', coalesce((
      select jsonb_agg(jsonb_build_object(
               'position', sq.position,
               'id', q.id,
               'prompt', q.prompt,
               'options', q.options,
               'kind', q.kind) order by sq.position)
      from v2.session_questions sq
      join v2.questions q on q.id = sq.question_id
      where sq.session_id = v_session.id), '[]'::jsonb),
    'answers', coalesce((
      select jsonb_agg(jsonb_build_object('position', a.position,
                                          'chosen', a.chosen_index,
                                          'correct', a.is_correct) order by a.position)
      from v2.session_answers a
      where a.session_id = v_session.id and a.student_id = v_student), '[]'::jsonb)
  );
end;
$$;

-- إجابة واحدة. أول إجابة بس هي اللي تتحسب، ومفيش إجابة بعد الوقت.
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

  v_correct := (p_chosen = v_question.correct_index);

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

-- الترتيب النهائي: النتيجة، والتعادل بالأسرع (أقل زمن لآخر إجابة)، وبعدها الأسبق دخول.
create or replace function v2.session_standings(p_session uuid)
returns jsonb
language sql
security definer
set search_path = v2, extensions
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'rank', r.rank,
           'name', r.nickname,
           'score', r.score,
           'correct', r.correct_count,
           'answered', r.answered_count) order by r.rank), '[]'::jsonb)
  from (
    select p.nickname, p.score, p.correct_count, p.answered_count,
           row_number() over (order by p.score desc,
                                       p.last_answer_at asc nulls last,
                                       p.joined_at asc) as rank
    from v2.session_players p
    where p.session_id = p_session
  ) r;
$$;

-- إنهاء السيشن (بيدوسها صاحب السيشن، أو لما الوقت يخلص).
create or replace function v2.session_finish(p_token text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_session v2.quiz_sessions%rowtype;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code)) for update;
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
  end if;
  if v_session.status = 'finished' then
    return jsonb_build_object('status', 'finished',
                              'standings', v2.session_standings(v_session.id));
  end if;

  update v2.quiz_sessions
     set status = 'finished', finished_at = now()
   where id = v_session.id;

  -- نقاط السيشن في رصيد منفصل عن اللعب الفردي.
  insert into v2.session_points (student_id, points, sessions_played, wins, updated_at)
  select p.student_id, p.score, 1, 0, now()
  from v2.session_players p where p.session_id = v_session.id
  on conflict (student_id) do update
    set points = v2.session_points.points + excluded.points,
        sessions_played = v2.session_points.sessions_played + 1,
        updated_at = now();

  -- الفايز بياخد فوز في رصيد السيشن.
  update v2.session_points sp
     set wins = sp.wins + 1
   where sp.student_id = (
     select p.student_id
     from v2.session_players p
     where p.session_id = v_session.id
     order by p.score desc, p.last_answer_at asc nulls last, p.joined_at asc
     limit 1);

  return jsonb_build_object('status', 'finished',
                            'standings', v2.session_standings(v_session.id));
end;
$$;

-- رصيد نقاط السيشن للاعب.
create or replace function v2.session_points_balance(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_row v2.session_points%rowtype;
begin
  select * into v_row from v2.session_points where student_id = v_student;
  return jsonb_build_object(
    'points', coalesce(v_row.points, 0),
    'sessions_played', coalesce(v_row.sessions_played, 0),
    'wins', coalesce(v_row.wins, 0)
  );
end;
$$;

grant execute on function v2.session_create(text, text, integer, uuid) to anon, authenticated;
grant execute on function v2.session_join(text, text) to anon, authenticated;
grant execute on function v2.session_lobby(text, text) to anon, authenticated;
grant execute on function v2.session_start(text, text) to anon, authenticated;
grant execute on function v2.session_state(text, text) to anon, authenticated;
grant execute on function v2.session_answer(text, text, integer, integer) to anon, authenticated;
grant execute on function v2.session_finish(text, text) to anon, authenticated;
grant execute on function v2.session_points_balance(text) to anon, authenticated;
