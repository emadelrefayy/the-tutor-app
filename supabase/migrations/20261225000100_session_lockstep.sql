-- ============================================================
-- the-tutor — السيشن الجماعي: نفس السؤال للكل في نفس اللحظة
-- ------------------------------------------------------------
-- قرار إيماد (٢٥ ديسمبر ٢٠٢٦): **متزامن**.
--   • كل الطلبة على نفس السؤال في نفس اللحظة.
--   • التنافس على مين يجاوب الأول.
--   • نقاط على السرعة.
--
-- قبل التعديل ده كان: تايمر واحد للسيشن كلها، وكل لاعب يمشي في الأسئلة
-- بسرعته. ده مش متزامن: طالب في السؤال ٧ وطالب في السؤال ٢، ومفيش تنافس
-- على «مين الأول» لأن كل واحد في سؤال مختلف.
--
-- الشكل الجديد:
--   ١. صاحب السيشن يدوس «ابدأ» → السيرفر يحط starts_at = now() + ٣ ثواني
--      (عدّاد ٣-٢-١ بيظهر للكل)، و per_question_seconds لكل سؤال.
--   ٢. رقم السؤال الحالي = floor((now() - starts_at) / per_question) + 1
--      — نفس الرقم لكل الطلبة في نفس الثانية، ومحسوب من ساعة السيرفر
--      مش من ساعة الموبايل.
--   ٣. الإجابة بتتقبل للسؤال الحالي بس. اللي يحاول يجاوب سؤال فات أو جاي
--      بيرجع له `not_current` — مفيش حد يسبق حد.
--   ٤. النقاط: ١٠ للصح + لحد ٥ زيادة حسب سرعة الإجابة جوه نافذة السؤال.
--
-- كل الدوال SECURITY DEFINER زي باقي المشروع، والتطبيق مش بيلمس جداول.
-- ============================================================

-- ------------------------------------------------------------
-- ١) الأعمدة الجديدة على السيشن
-- ------------------------------------------------------------
alter table v2.quiz_sessions
  add column if not exists starts_at timestamptz;

alter table v2.quiz_sessions
  add column if not exists per_question_seconds integer not null default 15;

comment on column v2.quiz_sessions.starts_at is
  'لحظة ظهور السؤال الأول (بعد عدّاد البداية). كل الطلبة بيحسبوا منها.';
comment on column v2.quiz_sessions.per_question_seconds is
  'مدة السؤال الواحد بالثواني. السيشن بتتقسم عليها بالتساوي.';

-- نقاط كل إجابة لوحدها: عشان نعرف السرعة كانت كام، وللمراجعة.
alter table v2.session_answers
  add column if not exists points integer not null default 0;

-- ------------------------------------------------------------
-- ٢) رقم السؤال الحالي — الحسبة الوحيدة اللي بتحدد «إحنا فين»
-- ------------------------------------------------------------
-- بتترجع ٠ قبل ما يبدأ العدّاد، و١..عدد الأسئلة جوه اللعب، وعدد+١ بعد النهاية.
create or replace function v2.session_position(
  p_starts_at   timestamptz,
  p_per_question integer,
  p_count       integer
)
returns integer
language sql
stable
as $$
  select case
           when p_starts_at is null then 0
           when now() < p_starts_at then 0
           else least(
                  p_count,
                  floor(extract(epoch from (now() - p_starts_at))
                        / greatest(1, p_per_question))::integer + 1)
         end;
$$;

-- ------------------------------------------------------------
-- ٣) الإنهاء التلقائي
-- ------------------------------------------------------------
-- بينهي السيشن في حالتين: الوقت خلص، أو كل اللاعبين جاوبوا كل الأسئلة.
-- الـ update مشروط بالحالة، فلو اتنادت مرتين في نفس اللحظة واحدة بس بتكسب
-- ومفيش نقاط بتتضاف مرتين.
create or replace function v2.session_auto_finish(p_session uuid)
returns boolean
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_session v2.quiz_sessions%rowtype;
  v_done    boolean;
begin
  select * into v_session from v2.quiz_sessions where id = p_session;
  if v_session.id is null or v_session.status <> 'running' then
    return false;
  end if;

  v_done := (v_session.ends_at is not null and now() >= v_session.ends_at)
         or not exists (
              select 1 from v2.session_players p
              where p.session_id = v_session.id
                and p.answered_count < v_session.question_count);

  if not v_done then
    return false;
  end if;

  update v2.quiz_sessions
     set status = 'finished', finished_at = now()
   where id = v_session.id and status = 'running';
  if not found then
    return false;
  end if;

  insert into v2.session_points (student_id, points, sessions_played, wins, updated_at)
  select p.student_id, p.score, 1, 0, now()
  from v2.session_players p where p.session_id = v_session.id
  on conflict (student_id) do update
    set points = v2.session_points.points + excluded.points,
        sessions_played = v2.session_points.sessions_played + 1,
        updated_at = now();

  update v2.session_points sp
     set wins = sp.wins + 1
   where sp.student_id = (
     select p.student_id
     from v2.session_players p
     where p.session_id = v_session.id
     order by p.score desc, p.last_answer_at asc nulls last, p.joined_at asc
     limit 1);

  return true;
end;
$$;

-- ------------------------------------------------------------
-- ٤) البدء: عدّاد ٣ ثواني لكل الطلبة في نفس اللحظة
-- ------------------------------------------------------------
create or replace function v2.session_start(p_token text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student  uuid := v2.auth_student(p_token);
  v_session  v2.quiz_sessions%rowtype;
  v_count    integer;
  v_window   integer;
  v_countdown constant integer := 3;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code)) for update;
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
  end if;
  if v_session.host_student <> v_student then
    return jsonb_build_object('error', 'not_host');
  end if;
  if v_session.status = 'running' then
    -- دوس مرتين مالوش لازمة: بنرجع نفس اللحظة اللي الكل بيلعب عليها.
    return jsonb_build_object(
      'starts_at', v_session.starts_at,
      'ends_at', v_session.ends_at,
      'per_question_seconds', v_session.per_question_seconds,
      'countdown_seconds', v2.session_countdown_left(v_session.starts_at));
  end if;
  if v_session.status <> 'lobby' then
    return jsonb_build_object('error', 'not_in_lobby');
  end if;

  v_count  := greatest(1, v_session.question_count);
  -- المدة الكلية متقسمة بالتساوي على الأسئلة، فالأسئلة كلها بنفس النافذة.
  v_window := greatest(1, (v_session.duration_seconds / v_count));

  update v2.quiz_sessions
     set status = 'running',
         started_at = now(),
         starts_at = now() + make_interval(secs => v_countdown),
         per_question_seconds = v_window,
         ends_at = now() + make_interval(secs => v_countdown + v_window * v_count)
   where id = v_session.id
   returning * into v_session;

  return jsonb_build_object(
    'starts_at', v_session.starts_at,
    'ends_at', v_session.ends_at,
    'per_question_seconds', v_session.per_question_seconds,
    'countdown_seconds', v2.session_countdown_left(v_session.starts_at));
end;
$$;

-- كام ثانية باقية في عدّاد البداية (٠ لو بدأ خلاص).
create or replace function v2.session_countdown_left(p_starts_at timestamptz)
returns integer
language sql
stable
as $$
  select case
           when p_starts_at is null then 0
           else greatest(0, ceil(extract(epoch from (p_starts_at - now())))::integer)
         end;
$$;

-- ------------------------------------------------------------
-- ٥) حالة السيشن للاعب: السؤال الحالي والوقت الباقي منه
-- ------------------------------------------------------------
create or replace function v2.session_state(p_token text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student  uuid := v2.auth_student(p_token);
  v_session  v2.quiz_sessions%rowtype;
  v_me       v2.session_players%rowtype;
  v_position integer;
  v_left     integer;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code));
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
  end if;

  -- السيشن اللي وقتها خلص بتتقفل هنا، فأول لاعب بيسأل بينهيها للكل.
  if v_session.status = 'running' then
    perform v2.session_auto_finish(v_session.id);
    select * into v_session from v2.quiz_sessions where id = v_session.id;
  end if;

  select * into v_me from v2.session_players
   where session_id = v_session.id and student_id = v_student;

  v_position := v2.session_position(v_session.starts_at,
                                    v_session.per_question_seconds,
                                    v_session.question_count);
  v_left := case
              when v_session.starts_at is null then 0
              when now() < v_session.starts_at then 0
              else greatest(0, ceil(extract(epoch from (
                     v_session.starts_at
                     + make_interval(secs => v_position * v_session.per_question_seconds)
                     - now())))::integer)
            end;

  return jsonb_build_object(
    'code', v_session.code,
    'status', v_session.status,
    'starts_at', v_session.starts_at,
    'ends_at', v_session.ends_at,
    'countdown_seconds', v2.session_countdown_left(v_session.starts_at),
    'per_question_seconds', v_session.per_question_seconds,
    'current_position', v_position,
    'seconds_left_in_question', v_left,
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
                                          'correct', a.is_correct,
                                          'points', a.points) order by a.position)
      from v2.session_answers a
      where a.session_id = v_session.id and a.student_id = v_student), '[]'::jsonb)
  );
end;
$$;

-- ------------------------------------------------------------
-- ٦) الإجابة: للسؤال الحالي بس، ونقاط على السرعة
-- ------------------------------------------------------------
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
  v_student  uuid := v2.auth_student(p_token);
  v_session  v2.quiz_sessions%rowtype;
  v_question v2.questions%rowtype;
  v_correct  boolean;
  v_current  integer;
  v_left     numeric;
  v_bonus    integer;
  v_points   integer;
  v_exists   boolean;
begin
  select * into v_session from v2.quiz_sessions where code = upper(btrim(p_code));
  if v_session.id is null then
    return jsonb_build_object('error', 'not_found');
  end if;
  if v_session.status <> 'running' or v_session.ends_at is null or now() > v_session.ends_at then
    return jsonb_build_object('error', 'closed');
  end if;

  v_current := v2.session_position(v_session.starts_at,
                                   v_session.per_question_seconds,
                                   v_session.question_count);
  if v_current = 0 then
    return jsonb_build_object('error', 'not_started');
  end if;
  -- متزامن: مفيش إجابة لسؤال فات ولا لسؤال لسه مجاش.
  if p_position <> v_current then
    return jsonb_build_object('error', 'not_current', 'current_position', v_current);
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

  -- الباقي من نافذة السؤال الحالي بالثواني (ممكن يطلع كسور).
  v_left := greatest(0, extract(epoch from (
              v_session.starts_at
              + make_interval(secs => v_current * v_session.per_question_seconds)
              - now())));

  -- ١٠ للصح، + لحد ٥ على السرعة: اللي يجاوب في أول السؤال ياخد ٥،
  -- واللي يجاوب في آخر لحظة ياخد ٠. الغلط بياخد صفر.
  v_bonus := case
               when not v_correct then 0
               else least(5, greatest(0,
                      ceil(5 * v_left / greatest(1, v_session.per_question_seconds))::integer))
             end;
  v_points := case when v_correct then 10 + v_bonus else 0 end;

  insert into v2.session_answers (session_id, student_id, position, chosen_index, is_correct, points)
  values (v_session.id, v_student, p_position, p_chosen, v_correct, v_points);

  update v2.session_players
     set answered_count = answered_count + 1,
         correct_count = correct_count + case when v_correct then 1 else 0 end,
         score = score + v_points,
         last_answer_at = now()
   where session_id = v_session.id and student_id = v_student;

  -- آخر سؤال: بنقفل السيشن على طول بدل ما الكل يستنى تايمر فاضي.
  if v_current >= v_session.question_count then
    perform v2.session_auto_finish(v_session.id);
  end if;

  return jsonb_build_object(
    'correct', v_correct,
    'points', v_points,
    'speed_bonus', v_bonus,
    'position', p_position,
    'current_position', v_current);
end;
$$;

-- ------------------------------------------------------------
-- ٧) غرفة الانتظار: تعرض عدّاد البداية كمان
-- ------------------------------------------------------------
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
    'starts_at', v_session.starts_at,
    'countdown_seconds', v2.session_countdown_left(v_session.starts_at),
    'per_question_seconds', v_session.per_question_seconds,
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

grant execute on function v2.session_start(text, text) to anon, authenticated;
grant execute on function v2.session_state(text, text) to anon, authenticated;
grant execute on function v2.session_answer(text, text, integer, integer) to anon, authenticated;
grant execute on function v2.session_lobby(text, text) to anon, authenticated;
