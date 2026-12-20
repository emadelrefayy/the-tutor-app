-- Behaviour checks for the scoring, ladder, cups and honour board.
--
-- Run against a fresh database that has all the migrations applied:
--   psql -h /tmp -p 55432 -U postgres -d game_test -v ON_ERROR_STOP=1 \
--        -f supabase/tests/scoring_checks.sql
--
-- Every check either prints `ok: ...` or stops the script with
-- `CHECK FAILED: ...`. There is no partial pass.

\set ON_ERROR_STOP on

create or replace function pg_temp.ok(p_cond boolean, p_label text)
returns void
language plpgsql
as $$
begin
  if p_cond is not true then
    raise exception 'CHECK FAILED: %', p_label;
  end if;
  raise notice 'ok: %', p_label;
end;
$$;

-- Expects a call to raise the given message.
create or replace function pg_temp.ok_raises(p_sql text, p_message text, p_label text)
returns void
language plpgsql
as $$
declare
  v_raised text;
begin
  begin
    execute p_sql;
  exception when others then
    v_raised := sqlerrm;
  end;

  if v_raised is distinct from p_message then
    raise exception 'CHECK FAILED: % (expected "%", got "%")', p_label, p_message, coalesce(v_raised, 'no error');
  end if;
  raise notice 'ok: %', p_label;
end;
$$;

-- Same, but only the start of the message has to match: Postgres names the
-- constraint it trips, and which one trips first is not the point of the check.
create or replace function pg_temp.ok_raises_like(p_sql text, p_pattern text, p_label text)
returns void
language plpgsql
as $$
declare
  v_raised text;
begin
  begin
    execute p_sql;
  exception when others then
    v_raised := sqlerrm;
  end;

  if v_raised is null or v_raised not like p_pattern then
    raise exception 'CHECK FAILED: % (expected like "%", got "%")', p_label, p_pattern, coalesce(v_raised, 'no error');
  end if;
  raise notice 'ok: %', p_label;
end;
$$;

create table if not exists checks_state (k text primary key, v text);
truncate checks_state;

-- ---------------------------------------------------------------- setup ------
do $$
declare
  v_key text := 'teacher-key-1';
  v jsonb;
  v_a jsonb;
  v_b jsonb;
  v_c jsonb;
  v_d jsonb;
begin
  perform v2.set_teacher_key(v_key);

  v := v2.teacher_add_student(v_key, 'طالب أ', 1);
  insert into checks_state values ('a_id', v->>'student_id');
  v := v2.teacher_add_student(v_key, 'طالب ب', 1);
  insert into checks_state values ('b_id', v->>'student_id');
  v := v2.teacher_add_student(v_key, 'طالب ج', 1);
  insert into checks_state values ('c_id', v->>'student_id');
  v := v2.teacher_add_student(v_key, 'طالب د', 2);
  insert into checks_state values ('d_id', v->>'student_id');

  v_a := v2.student_login('طالب أ', '1', '1111', 1);
  v_b := v2.student_login('طالب ب', '2', '2222', 1);
  v_c := v2.student_login('طالب ج', '3', '3333', 1);
  v_d := v2.student_login('طالب د', '1', '4444', 2);

  perform pg_temp.ok(v_a ? 'token', 'student A signs in and gets a token');
  perform pg_temp.ok(v_d ? 'token', 'student D (other grade) signs in and gets a token');

  insert into checks_state values ('a_token', v_a->>'token');
  insert into checks_state values ('b_token', v_b->>'token');
  insert into checks_state values ('c_token', v_c->>'token');
  insert into checks_state values ('d_token', v_d->>'token');
end;
$$;

-- --------------------------------------------------------------- scoring -----
do $$
declare
  v_a   text := (select v from checks_state where k = 'a_token');
  v_d   text := (select v from checks_state where k = 'd_token');
  v_aid uuid := (select v::uuid from checks_state where k = 'a_id');
  v_r   jsonb;
  v_n   integer;
begin
  -- Correct, easy question, no hint: 10 points from the server.
  v_r := v2.submit_attempt(v_a, 'g1-ar-u1-q001', 2, false);
  perform pg_temp.ok((v_r->>'correct')::boolean, 'correct answer is scored correct');
  perform pg_temp.ok((v_r->>'points')::integer = 10, 'easy correct answer gives 10 points');
  perform pg_temp.ok((v_r->>'duplicate')::boolean = false, 'first answer is not a duplicate');

  -- The same question again today: recorded, zero points, first result stands.
  v_r := v2.submit_attempt(v_a, 'g1-ar-u1-q001', 2, false);
  perform pg_temp.ok((v_r->>'duplicate')::boolean, 'second answer to the same question is a duplicate');
  perform pg_temp.ok((v_r->>'points')::integer = 0, 'duplicate answer scores zero');

  select count(*) into v_n from v2.attempts
   where student_id = v_aid and question_id = 'g1-ar-u1-q001';
  perform pg_temp.ok(v_n = 1, 'duplicate answer does not create a second row');

  -- Wrong answer: recorded, zero points.
  v_r := v2.submit_attempt(v_a, 'g1-en-u1-q001', 0, false);
  perform pg_temp.ok((v_r->>'correct')::boolean = false, 'wrong answer is scored wrong');
  perform pg_temp.ok((v_r->>'points')::integer = 0, 'wrong answer scores zero');

  -- Hint: the cost comes off the question's points, on the server.
  v_r := v2.submit_attempt(v_a, 'g1-ar-u1-q004', 2, true);
  perform pg_temp.ok((v_r->>'points')::integer = 10, 'medium answer with hint gives 15 minus 5');

  -- A question from another grade is refused even when the phone sends it.
  perform pg_temp.ok_raises(
    format('select v2.submit_attempt(%L, %L, 2, false)', v_d, 'g1-ar-u1-q001'),
    'not_allowed', 'a question from another grade is refused');

  -- An option index that is not on the question is refused.
  perform pg_temp.ok_raises(
    format('select v2.submit_attempt(%L, %L, 9, false)', v_a, 'q-en-3-1'),
    'not_allowed', 'out of range option is refused');

  -- An unknown question is refused.
  perform pg_temp.ok_raises(
    format('select v2.submit_attempt(%L, %L, 0, false)', v_a, 'q-does-not-exist'),
    'not_allowed', 'unknown question is refused');

  -- Attendance is written by the same call, once per answered question.
  perform pg_temp.ok(
    (select answered = 3 from v2.attendance
      where student_id = v_aid and day = v2.game_day()),
    'attendance counts three answered questions, not the duplicate');
end;
$$;

-- ------------------------------------------------------------- the ladder ----
do $$
declare
  v_a   text := (select v from checks_state where k = 'a_token');
  v_b   text := (select v from checks_state where k = 'b_token');
  v_c   text := (select v from checks_state where k = 'c_token');
  v_aid uuid := (select v::uuid from checks_state where k = 'a_id');
  v_bid uuid := (select v::uuid from checks_state where k = 'b_id');
  v_cid uuid := (select v::uuid from checks_state where k = 'c_id');
  v_week date := v2.game_week_start();
  v_rank_a integer;
  v_rank_b integer;
  v_rank_c integer;
  v_points bigint;
  v_json jsonb;
  v_capped jsonb;
begin
  perform v2.submit_attempt(v_b, 'g1-ar-u1-q001', 2, false);
  perform v2.submit_attempt(v_c, 'g1-ar-u1-q001', 2, false);

  select wb.rank, wb.points into v_rank_a, v_points
  from v2.weekly_board(v_a, v_week, 50) wb
  where wb.scope = 'grade' and wb.student_id = v_aid;
  perform pg_temp.ok(v_points = 20, 'student A has 20 points this week');
  perform pg_temp.ok(v_rank_a = 1, 'student A is first in grade 1');

  select wb.rank into v_rank_b from v2.weekly_board(v_a, v_week, 50) wb
   where wb.scope = 'grade' and wb.student_id = v_bid;
  select wb.rank into v_rank_c from v2.weekly_board(v_a, v_week, 50) wb
   where wb.scope = 'grade' and wb.student_id = v_cid;
  perform pg_temp.ok(v_rank_b = v_rank_c and v_rank_b = 2,
    'two students on equal points share second place');

  perform pg_temp.ok(
    exists (select 1 from v2.weekly_board(v_a, v_week, 50) wb
             where wb.scope = 'overall' and wb.student_id = v_aid),
    'the board has an overall table as well as the grade tables');

  -- The daily cap: an answer past it is recorded, scores zero, and says so.
  perform v2.teacher_set_setting('teacher-key-1', 'daily_scored_cap', '1'::jsonb, 'provisional');
  v_capped := v2.submit_attempt(v_b, 'g1-ar-u1-q004', 2, false);
  perform pg_temp.ok((v_capped->>'capped')::boolean, 'answer past the daily cap is flagged as capped');
  perform pg_temp.ok((v_capped->>'points')::integer = 0, 'answer past the daily cap scores zero');
  perform pg_temp.ok(
    (select capped and correct from v2.attempts
      where student_id = v_bid and question_id = 'g1-ar-u1-q004'),
    'capped answer is recorded and still marked correct');
  perform pg_temp.ok(
    (select points = 10 from v2.weekly_board(v_a, v_week, 50) wb
      where wb.scope = 'grade' and wb.student_id = v_bid),
    'the capped answer adds nothing to the week total');
  perform v2.teacher_set_setting('teacher-key-1', 'daily_scored_cap', '20'::jsonb, 'provisional');

  -- The student's own week view.
  v_json := v2.student_week(v_a);
  perform pg_temp.ok((v_json->>'points')::bigint = 20, 'student_week reports the week points');
  perform pg_temp.ok((v_json->>'grade_rank')::integer = 1, 'student_week reports the place in the grade');
  perform pg_temp.ok((v_json->>'next_medal_at')::integer = 400, 'student_week reports the next medal threshold');
end;
$$;

-- ------------------------------------------------------------- the cups ------
do $$
declare
  v_a   text := (select v from checks_state where k = 'a_token');
  v_aid uuid := (select v::uuid from checks_state where k = 'a_id');
  v_json jsonb;
begin
  -- A forged balance is the thing cups must ignore.
  update v2.balances set balance = 999999 where student_id = v_aid;

  v_json := v2.student_cups(v_a);
  perform pg_temp.ok((v_json->>'lifetime_points')::bigint = 20,
    'cups are counted from scored attempts, not from the stored balance');
  perform pg_temp.ok(jsonb_array_length(v_json->'cups') = 0, 'no cup is earned below the first threshold');
  perform pg_temp.ok((v_json->>'next_cup_at')::integer = 1000, 'the next cup threshold is reported');
end;
$$;

-- --------------------------------------------------- day, week, timezone ----
do $$
begin
  perform pg_temp.ok(v2.game_day('2026-12-18 23:30:00+02'::timestamptz) = '2026-12-18',
    'an answer at 23:30 Cairo time belongs to that day');
  perform pg_temp.ok(v2.game_day('2026-12-18 23:30:00+00'::timestamptz) = '2026-12-19',
    'the same instant in UTC is already the next day in Cairo');
  perform pg_temp.ok(v2.game_week_start('2026-12-19') = '2026-12-19',
    'Saturday starts a new week');
  perform pg_temp.ok(v2.game_week_start('2026-12-18') = '2026-12-12',
    'Friday still belongs to the week that started the Saturday before');
  perform pg_temp.ok(v2.game_week_start('2026-12-20') = '2026-12-19',
    'Sunday belongs to the week that started on Saturday');
end;
$$;

-- ------------------------------------------------------------ the honours ---
do $$
declare
  v_key text := 'teacher-key-1';
  v_a   text := (select v from checks_state where k = 'a_token');
  v_aid uuid := (select v::uuid from checks_state where k = 'a_id');
  v_entry uuid;
  v_json jsonb;
  v_path text;
begin
  perform pg_temp.ok_raises(
    format('select v2.teacher_grant_honour(%L, %L, %L)', 'wrong-key', v_aid, 'أتقن الكسور'),
    'not_allowed', 'a wrong teacher key cannot grant an honour');

  v_json := v2.teacher_grant_honour(v_key, v_aid, 'أتقن الكسور في تحدي الأسبوع');
  v_entry := (v_json->>'entry_id')::uuid;
  perform pg_temp.ok(v_entry is not null, 'the teacher grants an honour entry');
  insert into checks_state values ('entry', v_entry::text);

  perform pg_temp.ok(
    exists (select 1 from v2.honour_board(v_a) hb where hb.student_id = v_aid),
    'the entry appears on the honour board');

  -- No guardian consent, no photo.
  perform pg_temp.ok_raises(
    format('select v2.student_submit_honour_photo(%L, %L, %L)', v_a, v_entry, 'photos/a.png'),
    'consent_required', 'a photo cannot be submitted before the guardian consent is recorded');

  perform v2.teacher_record_consent(v_key, v_entry, 'ورقة إذن موقعة 19/12');

  v_json := v2.student_submit_honour_photo(v_a, v_entry, 'photos/a.png');
  perform pg_temp.ok(v_json->>'photo_status' = 'pending', 'the photo waits for review after submission');

  select hb.photo_url into v_path from v2.honour_board(v_a) hb where hb.student_id = v_aid;
  perform pg_temp.ok(v_path is null, 'a pending photo is not shown on the board');
  perform pg_temp.ok(
    (select photo_status = 'pending' from v2.honour_entries where id = v_entry),
    'the entry records that its photo is pending');

  -- The review is the second gate, and only the teacher can open it.
  perform pg_temp.ok_raises(
    format('select v2.teacher_review_honour_photo(%L, %L, true)', 'wrong-key', v_entry),
    'not_allowed', 'a wrong teacher key cannot approve a photo');

  perform v2.teacher_review_honour_photo(v_key, v_entry, true, null);
  select hb.photo_url into v_path from v2.honour_board(v_a) hb where hb.student_id = v_aid;
  perform pg_temp.ok(v_path = 'photos/a.png', 'an approved photo shows on the board');

  -- The attempt cap is a setting, and it holds.
  perform v2.teacher_set_setting('teacher-key-1', 'honour_photo_attempts_per_week', '1'::jsonb, 'provisional');
  perform pg_temp.ok_raises(
    format('select v2.student_submit_honour_photo(%L, %L, %L)', v_a, v_entry, 'photos/b.png'),
    'rate_limited', 'the weekly photo attempt limit is enforced');
  perform v2.teacher_set_setting('teacher-key-1', 'honour_photo_attempts_per_week', '3'::jsonb, 'provisional');

  -- Withdrawing clears the path so the file can be deleted, and the card keeps
  -- the entry itself.
  perform v2.student_withdraw_honour_photo(v_a, v_entry);
  perform pg_temp.ok(
    (select photo_status = 'withdrawn' and photo_path is null
       from v2.honour_entries where id = v_entry),
    'withdrawing a photo clears its path');
  perform pg_temp.ok(
    exists (select 1 from v2.honour_board(v_a) hb
             where hb.student_id = v_aid and hb.photo_url is null),
    'the honour entry stays on the board without a photo');

  -- Every photo decision is in the audit trail.
  perform pg_temp.ok(
    (select count(*) from v2.honour_photo_events where entry_id = v_entry) >= 4,
    'consent, submission, approval and withdrawal are all recorded');

  -- An expired entry leaves the board on its own.
  update v2.honour_entries set expires_at = now() - interval '1 day' where id = v_entry;
  perform pg_temp.ok(
    not exists (select 1 from v2.honour_board(v_a) hb where hb.student_id = v_aid),
    'an expired honour entry drops off the board');
  update v2.honour_entries set expires_at = now() + interval '7 days' where id = v_entry;
end;
$$;


-- ------------------------------------------------------- the teacher screens --
do $$
declare
  v_key    text := 'teacher-key-1';
  v_rows   integer;
  v_points bigint;
begin
  select count(*) into v_rows from v2.teacher_week_board(v_key);
  perform pg_temp.ok(v_rows = 4, 'the week board lists every active student');

  select max(wb.week_points) into v_points from v2.teacher_week_board(v_key) wb;
  perform pg_temp.ok(v_points = 20, 'the week board shows the leader on 20 points');

  perform pg_temp.ok(
    (select count(*) from v2.teacher_week_board(v_key) wb where wb.days_played = 1) = 3,
    'the week board counts the days each student showed up');

  perform pg_temp.ok(
    (select count(*) from v2.teacher_honour_entries(v_key)) >= 1,
    'the teacher sees the honour entries');

  perform pg_temp.ok(
    (select photo_status = 'withdrawn' from v2.teacher_honour_entries(v_key)
      where entry_id = (select id from v2.honour_entries order by earned_at limit 1)),
    'the teacher sees what happened to the photo');

  perform pg_temp.ok_raises(
    'select * from v2.teacher_week_board(''wrong'')',
    'not_allowed', 'the week board refuses a wrong key');
end;
$$;

-- ------------------------------------------------------- nothing is deleted --
do $$
declare
  v_aid uuid := (select v::uuid from checks_state where k = 'a_id');
  v_key text := 'teacher-key-1';
begin
  perform pg_temp.ok_raises_like(
    format('delete from v2.students where id = %L', v_aid),
    'update or delete on table "students" violates foreign key constraint%',
    'a student with history cannot be deleted, only retired');

  perform v2.teacher_retire_student(v_key, v_aid);
  perform pg_temp.ok(
    (select retired_at is not null from v2.students where id = v_aid),
    'a student can be retired instead');

  -- A retired student is gone from the board but keeps every row.
  perform pg_temp.ok(
    not exists (select 1 from v2.weekly_board(
                  (select v from checks_state where k = 'b_token'),
                  v2.game_week_start(), 50) wb
                 where wb.student_id = v_aid),
    'a retired student leaves the ladder');
  perform pg_temp.ok(
    (select count(*) from v2.attempts where student_id = v_aid) = 3,
    'a retired student keeps their attempts');
end;
$$;

-- ----------------------------------------------------------- the open list --
do $$
declare
  v_n integer;
begin
  select count(*) into v_n from v2.open_decisions;
  perform pg_temp.ok(v_n >= 13, 'the open decisions are readable as rows');
  perform pg_temp.ok(
    (select kind = 'provisional' from v2.game_settings where key = 'honour_eligibility_rule'),
    'the honour eligibility rule is still marked provisional');
end;
$$;

-- ------------------------------------------------ nothing reaches a table ---
do $$
declare
  v_table_grants  integer;
  v_column_grants integer;
  v_policies      integer;
begin
  select count(*) into v_table_grants
  from information_schema.role_table_grants g
  where g.table_schema = 'v2'
    and g.grantee in ('anon', 'authenticated', 'PUBLIC')
    and g.privilege_type in ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER');

  perform pg_temp.ok(v_table_grants = 0,
    'no table in v2 is readable or writable with a client key');

  select count(*) into v_column_grants
  from information_schema.column_privileges c
  where c.table_schema = 'v2'
    and c.grantee in ('anon', 'authenticated', 'PUBLIC')
    and c.privilege_type in ('SELECT', 'INSERT', 'UPDATE', 'REFERENCES');

  perform pg_temp.ok(v_column_grants = 0,
    'no column in v2 is granted to a client key either');

  select count(*) into v_policies
  from pg_policies p
  where p.schemaname = 'v2';

  perform pg_temp.ok(v_policies = 0,
    'v2 has no row level security policy, because nothing reaches a table');

  perform pg_temp.ok((v2.pack_version()->>'version')::integer = 4,
    'the live pack version comes from a function, not a table');

  perform pg_temp.ok(
    has_function_privilege('anon', 'v2.pack_version()', 'EXECUTE'),
    'anon may call pack_version, and only that kind of thing');
end;
$$;

\echo 'all checks passed'
