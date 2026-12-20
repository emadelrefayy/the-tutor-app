-- The teacher's side.
--
-- One key, stored only as a hash. These functions are the only place a short
-- student number is returned to anyone.
--
-- There is deliberately no delete function. A student is retired
-- (`retired_at`), never removed: the balance, the sessions and the login
-- history stay, and the foreign keys make a hard delete fail rather than
-- cascade.

create or replace function v2.assert_teacher(p_key text)
returns void
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_hash text;
begin
  select key_hash into v_hash from v2.teacher_keys where id = 1;
  if v_hash is null or v_hash <> v2.token_hash(p_key) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
end;
$$;

-- Run once, in the SQL editor, before the app is used:
--   select v2.set_teacher_key('a long phrase only you know');
-- After that it refuses to run again, so nobody can take the dashboard over
-- through the API. To change the key later, delete the row in the SQL editor
-- and run this again.
create or replace function v2.set_teacher_key(p_key text)
returns void
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  if length(btrim(coalesce(p_key, ''))) < 12 then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  if exists (select 1 from v2.teacher_keys where id = 1) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  insert into v2.teacher_keys (id, key_hash) values (1, v2.token_hash(p_key));
end;
$$;

create or replace function v2.teacher_roster(p_key text)
returns table (
  student_id   uuid,
  display_name text,
  grade        smallint,
  student_no   integer,
  balance      bigint,
  pin_set      boolean,
  last_seen_at timestamptz
)
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  perform v2.assert_teacher(p_key);

  return query
  select s.id,
         s.display_name,
         s.grade,
         s.student_no,
         coalesce(b.balance, 0)::bigint,
         (sec.pin_hash is not null),
         p.last_seen_at
  from v2.students s
  left join v2.balances b
    on b.student_id = s.id and b.grade = s.grade
  left join v2.student_secrets sec on sec.student_id = s.id
  left join v2.presence p on p.student_id = s.id
  where s.retired_at is null
  order by s.grade, s.student_no;
end;
$$;

-- Adds a student and gives them the next number in their grade. The advisory
-- lock makes two simultaneous adds in the same grade safe.
create or replace function v2.teacher_add_student(
  p_key   text,
  p_name  text,
  p_grade integer
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_name text := btrim(coalesce(p_name, ''));
  v_no   integer;
  v_id   uuid;
begin
  perform v2.assert_teacher(p_key);

  if v_name = '' or length(v_name) > 40 then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_grade is null or p_grade < 1 or p_grade > 6 then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  perform pg_advisory_xact_lock(hashtext('student_no:' || p_grade::text));

  select coalesce(max(student_no), 0) + 1 into v_no
  from v2.students
  where grade = p_grade;

  insert into v2.students (display_name, grade, student_no)
  values (v_name, p_grade::smallint, v_no)
  returning id into v_id;

  insert into v2.student_secrets (student_id) values (v_id)
  on conflict (student_id) do nothing;

  insert into v2.balances (student_id, grade, balance)
  values (v_id, p_grade::smallint, 0)
  on conflict (student_id, grade) do nothing;

  return jsonb_build_object(
    'student_id', v_id,
    'display_name', v_name,
    'grade', p_grade,
    'student_no', v_no,
    'balance', 0,
    'pin_set', false,
    'last_seen_at', null
  );
end;
$$;

-- Clears a PIN so the student can set a new one on their next login. Their
-- balance and history are untouched.
create or replace function v2.teacher_reset_pin(
  p_key        text,
  p_student_id uuid
)
returns void
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  perform v2.assert_teacher(p_key);

  update v2.student_secrets
     set pin_hash = null,
         pin_set_at = null,
         failed_attempts = 0,
         locked_until = null,
         updated_at = now()
   where student_id = p_student_id;
end;
$$;

-- Retiring keeps the history. This is the supported replacement for deleting.
create or replace function v2.teacher_retire_student(
  p_key        text,
  p_student_id uuid
)
returns void
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  perform v2.assert_teacher(p_key);

  update v2.students
     set retired_at = now()
   where id = p_student_id;

  update v2.login_sessions
     set revoked_at = now()
   where student_id = p_student_id and revoked_at is null;

  delete from v2.presence where student_id = p_student_id;
end;
$$;

grant execute on function v2.set_teacher_key(text) to anon, authenticated;
grant execute on function v2.teacher_roster(text) to anon, authenticated;
grant execute on function v2.teacher_add_student(text, text, integer) to anon, authenticated;
grant execute on function v2.teacher_reset_pin(text, uuid) to anon, authenticated;
grant execute on function v2.teacher_retire_student(text, uuid) to anon, authenticated;

-- Internal, and Postgres grants EXECUTE to PUBLIC by default: revoke PUBLIC.
revoke all on function v2.assert_teacher(text) from public;
