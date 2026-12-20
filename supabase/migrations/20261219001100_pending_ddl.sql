-- The pending work that only DDL can do, in one file.
--
-- Everything here is structure: two teacher screens, the two question columns
-- that a written question needs, the written-answer scoring, the fold, and the
-- grants that let the server key load content through the API afterwards.
--
-- It is the DDL half of migrations 00700, 00800, 00900 and 01000, assembled so
-- the SQL editor takes one paste instead of four. The rows of the content pack
-- are NOT here: they are loaded afterwards through the API, in batches, and
-- that is why the grants at the end exist.
--
-- Safe to run twice: every statement is create-or-replace, add-column-if-not-
-- exists, or a grant.

-- ------------------------------------------------------------------ 00700
-- What the teacher screens read.
--
-- Two lists the dashboard needs and no student function can give it: this
-- week's points and attendance per student, and the honour entries waiting for
-- a decision. Both are read-only, and both check the teacher key themselves,
-- like every other function in this schema.
--
-- Nothing here is a second ranking. `teacher_week_board` adds up the same
-- `attempts` rows `weekly_board` adds up, with the same tie rule, so a student
-- cannot see one place on the phone and another in the dashboard.

create or replace function v2.teacher_week_board(
  p_key        text,
  p_week_start date default null
)
returns table (
  place        integer,
  student_id   uuid,
  display_name text,
  grade        smallint,
  week_points  bigint,
  days_played  integer,
  correct      integer,
  answered     integer
)
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_week date := coalesce(p_week_start, v2.game_week_start());
begin
  perform v2.assert_teacher(p_key);

  return query
  with standing as (
    select s.id,
           s.display_name,
           s.grade,
           coalesce((select sum(a.points) from v2.attempts a
                      where a.student_id = s.id and a.week_start = v_week), 0)::bigint as pts,
           coalesce((select count(*) from v2.attendance att
                      where att.student_id = s.id
                        and att.day between v_week and v_week + 6), 0)::integer as days,
           coalesce((select sum(att.correct) from v2.attendance att
                      where att.student_id = s.id
                        and att.day between v_week and v_week + 6), 0)::integer as correct_answers,
           coalesce((select sum(att.answered) from v2.attendance att
                      where att.student_id = s.id
                        and att.day between v_week and v_week + 6), 0)::integer as answered_count
    from v2.students s
    where s.retired_at is null
      and s.is_test = false
  )
  select rank() over (order by st.pts desc)::integer as place,
         st.id,
         st.display_name,
         st.grade,
         st.pts,
         st.days,
         st.correct_answers,
         st.answered_count
  from standing st
  order by 1, 3;
end;
$$;

create or replace function v2.teacher_honour_entries(p_key text)
returns table (
  entry_id            uuid,
  student_id          uuid,
  display_name        text,
  grade               smallint,
  achievement         text,
  kind                text,
  week_start          date,
  earned_at           timestamptz,
  expires_at          timestamptz,
  photo_status        text,
  photo_path          text,
  photo_submitted_at  timestamptz,
  consent_at          timestamptz,
  photo_reject_reason text
)
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  perform v2.assert_teacher(p_key);

  return query
  select h.id,
         h.student_id,
         s.display_name,
         h.grade,
         h.achievement,
         h.kind,
         h.week_start,
         h.earned_at,
         h.expires_at,
         h.photo_status,
         h.photo_path,
         h.photo_submitted_at,
         h.consent_at,
         h.photo_reject_reason
  from v2.honour_entries h
  join v2.students s on s.id = h.student_id
  where h.withdrawn_at is null
  -- A photo waiting for him comes first: that is the only entry that needs him.
  order by (h.photo_status = 'pending') desc, h.earned_at desc;
end;
$$;

grant execute on function v2.teacher_week_board(text, date) to anon, authenticated;
grant execute on function v2.teacher_honour_entries(text) to anon, authenticated;

-- ------------------------------------- 00800, the two new columns only
-- A question is answered either by choosing one of its options or by
-- writing the answer. Both live in the same table, so one round can
-- draw either without a second list to keep in step.
alter table v2.questions
  add column if not exists kind text not null default 'choice';
alter table v2.questions
  add column if not exists accepted_answers jsonb not null default '[]'::jsonb;
alter table v2.questions drop constraint if exists questions_kind_check;
alter table v2.questions add constraint questions_kind_check
  check (kind in ('choice', 'written'));

-- ------------------------------------------------------------------ 00900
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

-- ------------------------------------------------------------------ 01000
-- The written-answer fold, exactly as the audit of the live game specified.
--
-- One fold, applied identically to both sides: the reference answer and what
-- the child typed go through the same function, never one side only.
--
--   0. tashkeel and tatweel come off both sides first, before anything else:
--      a child typing ذنبه for ذَنَبُهُ is right, and the live game already
--      does this
--   1. a leading ال is stripped from each word, before the hamza fold, twice
--      for a double article (الالكتاب)
--   2. hamza fold: ؤ becomes و, ئ becomes ي, and ء is dropped
--   3. apostrophes are deleted, not turned into spaces
--   4. a comma between two digits is a thousands separator and is deleted;
--      any other comma separates words
--   5. plus, minus, equals, less than and greater than stay as themselves
--   6. a reference is accepted with its parentheticals removed, and split on a
--      slash and on " أو " into separate accepted answers
--   7. if the fold empties an answer that was not empty, the raw trimmed
--      string is used instead
--
-- Then every pair is compared twice: article-insensitive with spaces
-- significant, and space-insensitive. Either one matching is a match.
--
-- Multiple choice and true/false are NOT compared as text anywhere: they are
-- graded by option index, so two options that read the same after folding
-- cannot make the wrong one look right.

create or replace function v2.fold_written_word(p_word text)
returns text
language plpgsql
immutable
as $$
declare
  v text := coalesce(p_word, '');
begin
  -- The article comes off first, before the hamza fold, twice if the word
  -- carries it twice.
  if v like 'الال%' then
    v := substr(v, 5);
  elsif v like 'ال%' then
    v := substr(v, 3);
  end if;

  v := replace(v, U&'\0624', U&'\0648');   -- ؤ -> و
  v := replace(v, U&'\0626', U&'\064A');   -- ئ -> ي
  v := replace(v, U&'\0621', '');          -- ء dropped
  return v;
end;
$$;

create or replace function v2.fold_written(p_text text, p_keep_spaces boolean)
returns text
language plpgsql
immutable
as $$
declare
  v_raw   text := btrim(coalesce(p_text, ''));
  v_text  text;
  v_words text[];
  v_out   text;
begin
  if v_raw = '' then
    return '';
  end if;

  -- Tashkeel and tatweel come off first, on both sides: a child typing
  -- ذنبه for ذَنَبُهُ is right.
  v_text := regexp_replace(v_raw, U&'[\064B-\0652\0670\0640]', '', 'g');

  -- Apostrophes are deleted, not turned into spaces.
  v_text := replace(v_text, '''', '');
  v_text := replace(v_text, U&'\2019', '');
  v_text := replace(v_text, U&'\2018', '');

  -- A comma between two digits is a thousands separator: 1,000 reads 1000.
  v_text := regexp_replace(v_text, '([0-9]),([0-9])', '\1\2', 'g');
  -- Any other comma separates words.
  v_text := replace(v_text, U&'\060C', ' ');
  v_text := replace(v_text, ',', ' ');

  v_words := regexp_split_to_array(btrim(v_text), '\s+');
  select string_agg(v2.fold_written_word(w),
                    case when p_keep_spaces then ' ' else '' end)
    into v_out
    from unnest(v_words) as w
   where w <> '';

  v_out := coalesce(v_out, '');
  -- A fold that empties a non-empty answer has nothing to compare, so the raw
  -- trimmed text is used instead.
  if v_out = '' then
    return v_raw;
  end if;
  return v_out;
end;
$$;

-- One reference can stand for several answers: "(الكلب) / الكلاب أو كلب".
create or replace function v2.expand_written(p_text text)
returns setof text
language sql
immutable
as $$
  with no_parens as (
    select btrim(regexp_replace(coalesce(p_text, ''), '\([^)]*\)', '', 'g')) as t
  ),
  parts as (
    select btrim(part) as part
      from no_parens,
           unnest(regexp_split_to_array(no_parens.t, '\s*/\s*|\s+أو\s+')) as part
  )
  select part from parts where part <> '';
$$;

create or replace function v2.written_answer_matches(p_accepted jsonb, p_answer text)
returns boolean
language sql
immutable
as $$
  -- Both sides go through the same fold, and both sides are expanded the same
  -- way: a reference that reads "الكلب / الكلاب" must accept itself, and the
  -- child's side is never treated more strictly than the reference.
  with candidates as (
    select v2.expand_written(value) as piece
      from jsonb_array_elements_text(coalesce(p_accepted, '[]'::jsonb)) as a(value)
  ),
  answers as (
    select v2.expand_written(coalesce(p_answer, '')) as piece
  )
  select btrim(coalesce(p_answer, '')) <> ''
     and exists (
       select 1
         from candidates c
         join answers an on true
        where v2.fold_written(c.piece, true)
                = v2.fold_written(an.piece, true)
           or v2.fold_written(c.piece, false)
                = v2.fold_written(an.piece, false)
     );
$$;

-- The old provisional folder is kept, revoked, so the report can measure what
-- the change did instead of trusting a memory of it.
revoke all on function v2.normalise_written(text) from public;

-- The fold and its helpers are internal: the two submit doors are the only way
-- in, and they call written_answer_matches themselves.
revoke all on function v2.fold_written_word(text) from public;
revoke all on function v2.fold_written(text, boolean) from public;
revoke all on function v2.expand_written(text) from public;
revoke all on function v2.written_answer_matches(jsonb, text) from public;

-- ------------------------------------------------------------------ grants
-- The server key (service_role) loads the content pack through the API, so it
-- needs the content tables and nothing else. It never reaches a student row, a
-- secret, an attempt or a teacher key: those keep their zero grants, and the
-- app still reads content only through the security-definer functions.
-- Guarded, so the file also runs on a database where that role does not exist
-- (a local test database, for example) instead of stopping halfway.
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant usage on schema v2 to service_role';
    execute 'grant select, insert, update, delete on '
            'v2.questions, v2.content_packs, v2.subjects to service_role';
  else
    raise notice 'service_role is not a role here, so no grants were made';
  end if;
end;
$$;
