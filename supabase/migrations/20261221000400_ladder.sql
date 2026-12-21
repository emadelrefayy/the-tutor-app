-- ---------------------------------------------------------------------------
-- السلم: ١١ مستوى، غلطة واحدة بتوقف الجولة، و٥٠٠ جنيه لو وصلت للقمة.
--
-- القواعد دي منقولة من كود اللعبة القديمة (`app.js`): الصعوبة بتتدرج
-- [1,1,1,2,2,2,2,2,3,3,3]، والمكافأة ٥٠٠ مقسومة ٤٥ لكل مستوى و٥٠ على الأخير،
-- وتلميحين مجانًا في الجولة كلها، والتخطي زي الغلط.
--
-- الطريقة: الإجابات ما تروحش للسيرفر غير عند القمة. السلم اللي بيقف ما يبعتش
-- أي حاجة خالص — لا صفوف ولا نقاط — بالظبط زي القديمة. والسيرفر هو اللي
-- يعيد تصحيح الإجابات بنفسه في `ladder_top`؛ ما بيصدّقش أي «صح/غلط» من الموبايل.
--
-- المكافأة بتتسجل في `ladder_runs.bonus_points` (سجل)، وبتتحط في دفتر النقاط
-- على آخر إجابة (عشان كل الدوال اللي بتجمع النقاط تشوفها من غير أي تعديل
-- عليها — مسار واحد للنقاط، مش اتنين).
-- ---------------------------------------------------------------------------

create table if not exists v2.ladder_runs (
  id           uuid primary key default gen_random_uuid(),
  student_id   uuid     not null references v2.students (id) on delete restrict,
  grade        smallint not null check (grade between 1 and 6),
  level_count  smallint not null default 11,
  status       text     not null default 'running'
               check (status in ('running', 'topped', 'abandoned')),
  bonus_points integer  not null default 0 check (bonus_points >= 0),
  points_awarded integer not null default 0 check (points_awarded >= 0),
  started_at   timestamptz not null default now(),
  finished_at  timestamptz,
  day          date     not null,
  week_start   date     not null
);

create index if not exists ladder_runs_student_idx
  on v2.ladder_runs (student_id, status);

alter table v2.ladder_runs enable row level security;

revoke all on v2.ladder_runs from anon, authenticated;

-- ---------------------------------------------------------------------------
-- قواعد السلم في مكان واحد، عشان التطبيق والسيرفر يقرأوا نفس الأرقام.
-- ---------------------------------------------------------------------------
create or replace function v2.ladder_rules()
returns jsonb
language sql
immutable
as $$
  select jsonb_build_object(
    'level_count', 11,
    'total', 500,
    'points_per_level', 45,
    'last_level_points', 50,
    'hints', 2,
    'difficulties', jsonb_build_array(1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3)
  );
$$;

-- ---------------------------------------------------------------------------
-- جولة مفتوحة أكتر من ٢٤ ساعة بتتحول `abandoned`.
--
-- من غير كرون ولا جدولة (قرار إيماد): بتتحول لما الطالب يبدأ سلم جديد، أو لما
-- حد يقرأ الجولة دي.
-- ---------------------------------------------------------------------------
create or replace function v2.ladder_sweep(p_student uuid)
returns void
language sql
security definer
set search_path = v2, extensions
as $$
  update v2.ladder_runs
     set status = 'abandoned', finished_at = now()
   where student_id = p_student
     and status = 'running'
     and started_at < now() - interval '24 hours';
$$;

-- ---------------------------------------------------------------------------
-- بداية جولة سلم.
-- ---------------------------------------------------------------------------
create or replace function v2.start_ladder(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_grade   smallint;
  v_run     v2.ladder_runs%rowtype;
  v_rules   jsonb := v2.ladder_rules();
begin
  select grade into v_grade from v2.students where id = v_student;
  if v_grade is null then
    raise exception 'unauthenticated' using errcode = 'P0001';
  end if;

  perform v2.ladder_sweep(v_student);

  -- سلم واحد بس في نفس الوقت: أي جولة لسه شغالة بتتقفل لما واحدة جديدة تبدأ.
  update v2.ladder_runs
     set status = 'abandoned', finished_at = now()
   where student_id = v_student and status = 'running';

  insert into v2.ladder_runs (student_id, grade, level_count, day, week_start)
  values (
    v_student,
    v_grade,
    (v_rules ->> 'level_count')::smallint,
    v2.game_day(),
    v2.game_week_start()
  )
  returning * into v_run;

  return jsonb_build_object(
    'ladder_run_id', v_run.id,
    'level_count', (v_rules ->> 'level_count')::integer,
    'total', (v_rules ->> 'total')::integer,
    'points_per_level', (v_rules ->> 'points_per_level')::integer,
    'last_level_points', (v_rules ->> 'last_level_points')::integer,
    'hints', (v_rules ->> 'hints')::integer,
    'difficulties', v_rules -> 'difficulties'
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- القمة: التطبيق بيبعت الـ١١ إجابة مرة واحدة، والسيرفر يصححها بنفسه.
--
-- p_answers شكلها: [{"question_id": "...", "chosen_index": 2, "hint_used": false}, ...]
-- بترتيب المستويات من ١ لـ١١.
--
-- لو أي إجابة غلط: الجولة بتبقى `abandoned` وما بيتسجلش أي حاجة، وبترجّع
-- {topped: false, failed: true, level: n}. مفيش نقاط.
-- ---------------------------------------------------------------------------
create or replace function v2.ladder_top(
  p_token   text,
  p_run     uuid,
  p_answers jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student   uuid := v2.auth_student(p_token);
  v_grade     smallint;
  v_run       v2.ladder_runs%rowtype;
  v_rules     jsonb := v2.ladder_rules();
  v_count     integer := (v_rules ->> 'level_count')::integer;
  v_bonus     integer := (v_rules ->> 'total')::integer;
  v_pack      uuid;
  v_day       date := v2.game_day();
  v_week      date := v2.game_week_start();
  v_cap       integer := v2.setting_int('daily_scored_cap', 20);
  v_hint_cost integer := v2.setting_int('hint_cost', 5);
  v_scored    integer;
  v_answer    jsonb;
  v_question  v2.questions%rowtype;
  v_index     integer;
  v_chosen    integer;
  v_hint      boolean;
  v_correct   boolean;
  v_base      integer;
  v_points    integer;
  v_total     integer := 0;
  v_awarded   integer := 0;
  v_dup       boolean;
begin
  select grade into v_grade from v2.students where id = v_student;
  if v_grade is null then
    raise exception 'unauthenticated' using errcode = 'P0001';
  end if;

  select * into v_run from v2.ladder_runs where id = p_run;
  if v_run.id is null or v_run.student_id <> v_student then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_run.status <> 'running' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  -- جولة عدّت ٢٤ ساعة مالهاش مكافأة.
  if v_run.started_at < now() - interval '24 hours' then
    update v2.ladder_runs
       set status = 'abandoned', finished_at = now()
     where id = v_run.id;
    return jsonb_build_object('topped', false, 'failed', true, 'reason', 'expired');
  end if;

  if p_answers is null or jsonb_typeof(p_answers) <> 'array'
     or jsonb_array_length(p_answers) <> v_count then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  select p.id into v_pack from v2.content_packs p where p.is_active limit 1;
  if v_pack is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  -- ١) التصحيح كله الأول، قبل أي كتابة. لو فيه أي غلط، مفيش أي حاجة بتتسجل.
  for v_index in 0 .. v_count - 1 loop
    v_answer := p_answers -> v_index;
    v_chosen := nullif(v_answer ->> 'chosen_index', '')::integer;

    select * into v_question
      from v2.questions q
     where q.id = (v_answer ->> 'question_id')
       and q.pack_id = v_pack;

    if v_question.id is null or v_question.grade <> v_grade then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    if v_question.kind <> 'choice' then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    if v_chosen is null or v_chosen < 0
       or v_chosen >= jsonb_array_length(v_question.options) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;

    v_correct := (v_chosen = v_question.correct_index);
    if not v_correct then
      update v2.ladder_runs
         set status = 'abandoned', finished_at = now()
       where id = v_run.id;
      return jsonb_build_object(
        'topped', false,
        'failed', true,
        'level', v_index + 1,
        'question_id', v_question.id
      );
    end if;
  end loop;

  -- ٢) وصل للقمة: تسجيل الإجابات بالترتيب، بنفس قواعد التسجيل العادية
  --    (نقاط الصعوبة، خصم التلميح، السقف اليومي، ومنع التكرار).
  for v_index in 0 .. v_count - 1 loop
    v_answer := p_answers -> v_index;
    v_chosen := (v_answer ->> 'chosen_index')::integer;
    v_hint   := coalesce((v_answer ->> 'hint_used')::boolean, false);

    select * into v_question
      from v2.questions q
     where q.id = (v_answer ->> 'question_id')
       and q.pack_id = v_pack;

    v_base := case v_question.difficulty
                when 1 then v2.setting_int('points_easy', 10)
                when 2 then v2.setting_int('points_medium', 15)
                else v2.setting_int('points_hard', 20)
              end;

    select exists (
      select 1 from v2.attempts a
       where a.student_id = v_student
         and a.question_id = v_question.id
         and a.day = v_day
    ) into v_dup;

    select count(*) into v_scored
      from v2.attempts a
     where a.student_id = v_student and a.day = v_day and a.counted;

    if v_dup then
      v_points := 0;
    elsif v_scored >= v_cap then
      v_points := 0;
    else
      v_points := greatest(0, v_base - (case when v_hint then v_hint_cost else 0 end));
    end if;

    -- المكافأة بتتحط على آخر إجابة، عشان كل الدوال اللي بتجمع النقاط تشوفها.
    if v_index = v_count - 1 then
      v_points := v_points + v_bonus;
    end if;

    insert into v2.attempts (
      student_id, question_id, grade, subject_id, difficulty, chosen_index,
      correct, hint_used, points, counted, capped, day, week_start
    ) values (
      v_student, v_question.id, v_question.grade, v_question.subject_id,
      v_question.difficulty, v_chosen::smallint, true, v_hint, v_points,
      (v_points > 0), (v_scored >= v_cap and not v_dup), v_day, v_week
    );

    insert into v2.attendance as att (student_id, day, answered, correct)
    values (v_student, v_day, 1, 1)
    on conflict (student_id, day) do update
      set answered = att.answered + 1,
          correct  = att.correct + 1;

    v_total := v_total + v_points;
  end loop;

  -- النقاط العادية بس (من غير المكافأة) في points_awarded، والمكافأة في عمودها.
  v_awarded := v_total - v_bonus;

  update v2.ladder_runs
     set status = 'topped',
         finished_at = now(),
         bonus_points = v_bonus,
         points_awarded = v_awarded
   where id = v_run.id;

  return jsonb_build_object(
    'topped', true,
    'failed', false,
    'level_count', v_count,
    'points', v_awarded,
    'bonus', v_bonus,
    'total', v_total
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- قراءة جولة (بتحوّل القديم لـabandoned الأول، زي القرار).
-- ---------------------------------------------------------------------------
create or replace function v2.ladder_run(p_token text, p_run uuid)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_run     v2.ladder_runs%rowtype;
begin
  perform v2.ladder_sweep(v_student);

  select * into v_run from v2.ladder_runs where id = p_run;
  if v_run.id is null or v_run.student_id <> v_student then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  return jsonb_build_object(
    'ladder_run_id', v_run.id,
    'status', v_run.status,
    'level_count', v_run.level_count,
    'bonus_points', v_run.bonus_points,
    'points_awarded', v_run.points_awarded,
    'started_at', v_run.started_at,
    'finished_at', v_run.finished_at
  );
end;
$$;

grant execute on function v2.start_ladder(text) to anon, authenticated;
grant execute on function v2.ladder_top(text, uuid, jsonb) to anon, authenticated;
grant execute on function v2.ladder_run(text, uuid) to anon, authenticated;

revoke all on function v2.ladder_rules() from public;
revoke all on function v2.ladder_sweep(uuid) from public;
