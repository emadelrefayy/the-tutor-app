-- Scoring, and the settings every open policy hangs on.
--
-- The rule this migration exists to enforce: a student's device sends *what it
-- chose*, never *how many points it earned*. The server looks the answer up in
-- the live content pack, decides right or wrong, and writes the points itself.
-- No function in this file accepts a point value from a client.
--
-- Every number a policy would need (points per difficulty, the daily cap, the
-- week start, medal and cup thresholds) lives in `game_settings` with
-- kind = 'provisional'. Nothing here chooses a policy: it makes each one a row
-- that can be changed without touching code, and `select key from
-- game_settings where kind = 'provisional'` is the open list.

create table if not exists v2.game_settings (
  key        text primary key,
  value      jsonb       not null,
  -- provisional: a default we picked so the machine can run, awaiting his call.
  -- decided: he has chosen it; changing it is a deliberate act.
  kind       text        not null default 'provisional'
             check (kind in ('provisional', 'decided')),
  note       text        not null default '',
  updated_at timestamptz not null default now()
);

alter table v2.game_settings enable row level security;
revoke all on v2.game_settings from anon, authenticated;

insert into v2.game_settings (key, value, kind, note) values
  ('points_easy',        '10'::jsonb,  'provisional', 'نقاط السؤال السهل'),
  ('points_medium',      '15'::jsonb,  'provisional', 'نقاط السؤال المتوسط'),
  ('points_hard',        '20'::jsonb,  'provisional', 'نقاط السؤال الصعب'),
  ('hint_cost',          '5'::jsonb,   'provisional', 'خصم المساعدة من نقاط السؤال'),
  ('daily_scored_cap',   '20'::jsonb,  'provisional', 'أقصى عدد أسئلة بتتحسب في اليوم'),
  ('week_start_dow',     '6'::jsonb,   'provisional', '6 = السبت. بداية أسبوع المسابقة'),
  ('game_timezone',      '"Africa/Cairo"'::jsonb, 'provisional', 'التوقيت اللي بيتحدد بيه اليوم والأسبوع'),
  ('weekly_medal_thresholds', '[400, 800, 1200]'::jsonb, 'provisional', 'حدود أوسمة الأسبوع'),
  ('cup_thresholds',     '[1000, 3000, 6000, 12000, 25000]'::jsonb, 'provisional', 'حدود كؤوس العمر'),
  ('star_streak_days',   '5'::jsonb,   'provisional', 'عدد الأيام المتتالية للنجمة'),
  ('honour_eligibility_rule', '"manual"'::jsonb, 'provisional',
   'manual | achievement | rank | both — لسه مااتحسمتش، والافتراضي يدوي'),
  ('honour_entry_lifetime_days', '7'::jsonb, 'provisional', 'مدة بقاء مدخل الشرف'),
  ('honour_photo_attempts_per_week', '3'::jsonb, 'provisional', 'حد محاولات رفع الصورة في الأسبوع')
on conflict (key) do nothing;

-- Reads a setting as an integer. A missing or malformed setting falls back to
-- the caller's default rather than failing a student's answer.
create or replace function v2.setting_int(p_key text, p_fallback integer)
returns integer
language sql
stable
security definer
set search_path = v2, extensions
as $$
  select coalesce(
    (select case
              when jsonb_typeof(value) = 'number' then (value #>> '{}')::integer
              when jsonb_typeof(value) = 'string' then nullif(value #>> '{}', '')::integer
              else null
            end
       from v2.game_settings
      where key = p_key),
    p_fallback
  );
$$;

create or replace function v2.setting_text(p_key text, p_fallback text)
returns text
language sql
stable
security definer
set search_path = v2, extensions
as $$
  select coalesce(
    (select case when jsonb_typeof(value) = 'string' then value #>> '{}' else null end
       from v2.game_settings
      where key = p_key),
    p_fallback
  );
$$;

create or replace function v2.setting_json(p_key text)
returns jsonb
language sql
stable
security definer
set search_path = v2, extensions
as $$
  select value from v2.game_settings where key = p_key;
$$;

-- The game day and week, in the game's timezone, so a phone's clock cannot
-- move an attempt into another week.
create or replace function v2.game_day(p_at timestamptz default now())
returns date
language sql
stable
security definer
set search_path = v2, extensions
as $$
  select (coalesce(p_at, now()) at time zone v2.setting_text('game_timezone', 'Africa/Cairo'))::date;
$$;

create or replace function v2.game_week_start(p_day date default null)
returns date
language sql
stable
security definer
set search_path = v2, extensions
as $$
  select d - (((extract(dow from d)::integer - v2.setting_int('week_start_dow', 6)) + 7) % 7)
  from (select coalesce(p_day, v2.game_day()) as d) x;
$$;

-- ---------------------------------------------------------------------------
-- Attempts: the only place points are created.
-- ---------------------------------------------------------------------------
create table if not exists v2.attempts (
  id               uuid primary key default gen_random_uuid(),
  student_id       uuid     not null references v2.students (id) on delete restrict,
  question_id      text     not null references v2.questions (id) on delete restrict,
  grade            smallint not null,
  subject_id       text,
  difficulty       smallint not null,
  chosen_index     smallint not null,
  correct          boolean  not null,
  hint_used        boolean  not null default false,
  -- Written by the server. There is no path that lets a client set this.
  points           integer  not null default 0 check (points >= 0),
  counted          boolean  not null default true,
  capped           boolean  not null default false,
  client_answered_at timestamptz,
  received_at      timestamptz not null default now(),
  day              date     not null,
  week_start       date     not null,
  -- One score per question per student per day, whatever screen it came from.
  unique (student_id, question_id, day)
);

create index if not exists attempts_student_week_idx
  on v2.attempts (student_id, week_start);
create index if not exists attempts_week_idx
  on v2.attempts (week_start, grade);

alter table v2.attempts enable row level security;
revoke all on v2.attempts from anon, authenticated;

-- ---------------------------------------------------------------------------
-- Attendance: which days a student actually played, kept by the scoring
-- function so it can never disagree with the attempts table.
-- ---------------------------------------------------------------------------
create table if not exists v2.attendance (
  student_id uuid     not null references v2.students (id) on delete restrict,
  day        date     not null,
  answered   integer  not null default 0,
  correct    integer  not null default 0,
  primary key (student_id, day)
);

alter table v2.attendance enable row level security;
revoke all on v2.attendance from anon, authenticated;

-- ---------------------------------------------------------------------------
-- The scoring call.
--
-- Returns what the server decided. A duplicate answer scores zero and says so;
-- an answer past the daily cap is recorded but scores zero; a wrong answer is
-- recorded and scores zero. None of those is an error, because the student did
-- answer and the history should show it.
-- ---------------------------------------------------------------------------
create or replace function v2.submit_attempt(
  p_token        text,
  p_question_id  text,
  p_chosen_index integer,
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
  if p_chosen_index is null or p_chosen_index < 0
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

  v_correct := (p_chosen_index = v_question.correct_index);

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
    correct, hint_used, points, counted, capped, client_answered_at, day, week_start
  ) values (
    v_student, p_question_id, v_question.grade, v_question.subject_id, v_question.difficulty,
    p_chosen_index::smallint, v_correct, coalesce(p_hint_used, false), v_points,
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

grant execute on function v2.submit_attempt(text, text, integer, boolean, timestamptz) to anon, authenticated;

-- Helpers are internal.
revoke all on function v2.setting_int(text, integer) from public;
revoke all on function v2.setting_text(text, text) from public;
revoke all on function v2.setting_json(text) from public;
revoke all on function v2.game_day(timestamptz) from public;
revoke all on function v2.game_week_start(date) from public;
