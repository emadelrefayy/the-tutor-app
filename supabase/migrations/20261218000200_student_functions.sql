-- Everything a student's device can do.
--
-- Each function is SECURITY DEFINER: it runs with the owner's rights, so the
-- client never needs (and never gets) table privileges. Each one starts by
-- resolving a session token, or by checking the PIN.

-- Names match regardless of spacing, case, the Arabic letter variants children
-- type differently (أ / ا, ى / ي, ة / ه), Arabic diacritics, and tatweel.
create or replace function v2.norm_name(p text)
returns text
language sql
immutable
as $$
  select lower(
    regexp_replace(
      translate(
        regexp_replace(btrim(coalesce(p, '')), U&'[\064B-\0652\0670\0640]', '', 'g'),
        'أإآٱىة', 'اااايه'
      ),
      '\s+', ' ', 'g'
    )
  );
$$;

-- Accepts Arabic-Indic digits, because that is what an Arabic keyboard types.
create or replace function v2.norm_number(p text)
returns integer
language sql
immutable
as $$
  select nullif(
    regexp_replace(
      translate(coalesce(p, ''), '٠١٢٣٤٥٦٧٨٩', '0123456789'),
      '[^0-9]', '', 'g'
    ),
    ''
  )::integer;
$$;

create or replace function v2.token_hash(p_token text)
returns text
language sql
immutable
as $$
  select encode(digest(coalesce(p_token, ''), 'sha256'), 'hex');
$$;

-- Resolves a session token to a student, or refuses. Every student function
-- below starts with this.
create or replace function v2.auth_student(p_token text)
returns uuid
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid;
begin
  select s.student_id into v_student
  from v2.login_sessions s
  join v2.students st on st.id = s.student_id
  where s.token_hash = v2.token_hash(p_token)
    and s.revoked_at is null
    and s.expires_at > now()
    and st.retired_at is null;

  if v_student is null then
    raise exception 'unauthenticated' using errcode = 'P0001';
  end if;

  update v2.login_sessions
     set last_used_at = now()
   where token_hash = v2.token_hash(p_token);

  return v_student;
end;
$$;

-- ---------------------------------------------------------------------------
-- The one login call: name + short number + PIN.
--
-- A row with no PIN yet is claimed by the first login: whatever PIN is sent
-- becomes that student's PIN. Everything else must match the stored hash.
-- On success it returns a session token, the display name and the grade, and
-- never the short number or the PIN.
-- On refusal it returns {"error": "invalid_credentials" | "locked" |
-- "ambiguous_identity"} rather than raising: a raised exception would roll back
-- the failed-attempt counter and the attempt log, and then five wrong PINs
-- would never lock anything.
-- ---------------------------------------------------------------------------
create or replace function v2.student_login(
  p_name   text,
  p_number text,
  p_pin    text,
  p_grade  integer default null
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_name     text := v2.norm_name(p_name);
  v_no       integer := v2.norm_number(p_number);
  v_pin      text := btrim(coalesce(p_pin, ''));
  v_matches  uuid[] := '{}';
  v_id       uuid;
  v_secret   v2.student_secrets%rowtype;
  v_student  v2.students%rowtype;
  v_token    text;
begin
  if v_name = '' or v_no is null or v_pin = '' or length(v_pin) > 20 then
    insert into v2.login_events (attempted_name, success)
    values (left(coalesce(p_name, ''), 60), false);
    return jsonb_build_object('error', 'invalid_credentials');
  end if;

  -- Candidates: same name, same number, same grade when one was given.
  for v_id in
    select s.id
    from v2.students s
    where v2.norm_name(s.display_name) = v_name
      and s.student_no = v_no
      and s.retired_at is null
      and (p_grade is null or s.grade = p_grade)
  loop
    insert into v2.student_secrets (student_id)
    values (v_id)
    on conflict (student_id) do nothing;

    select * into v_secret from v2.student_secrets where student_id = v_id;

    if v_secret.locked_until is not null and v_secret.locked_until > now() then
      -- No write happens on a locked attempt, and the answer carries the
      -- reason. Raising instead would roll the attempt log back.
      insert into v2.login_events (student_id, attempted_name, success)
      values (v_id, left(coalesce(p_name, ''), 60), false);
      return jsonb_build_object('error', 'locked');
    end if;

    if v_secret.pin_hash is null then
      -- First login claims the row.
      update v2.student_secrets
         set pin_hash = crypt(v_pin, gen_salt('bf', 10)),
             pin_set_at = now(),
             failed_attempts = 0,
             locked_until = null,
             updated_at = now()
       where student_id = v_id;
      v_matches := array_append(v_matches, v_id);
    elsif v_secret.pin_hash = crypt(v_pin, v_secret.pin_hash) then
      update v2.student_secrets
         set failed_attempts = 0,
             locked_until = null,
             updated_at = now()
       where student_id = v_id;
      v_matches := array_append(v_matches, v_id);
    else
      update v2.student_secrets
         set failed_attempts = failed_attempts + 1,
             locked_until = case
               when failed_attempts + 1 >= 5 then now() + interval '15 minutes'
               else locked_until
             end,
             updated_at = now()
       where student_id = v_id;
    end if;
  end loop;

  if array_length(v_matches, 1) is null then
    insert into v2.login_events (attempted_name, success)
    values (left(coalesce(p_name, ''), 60), false);
    return jsonb_build_object('error', 'invalid_credentials');
  end if;

  if array_length(v_matches, 1) > 1 then
    -- Two students in different grades share both name and number, and both
    -- PINs matched. Refusing is better than signing in the wrong child.
    insert into v2.login_events (student_id, attempted_name, success)
    values (v_matches[1], left(coalesce(p_name, ''), 60), false);
    return jsonb_build_object('error', 'ambiguous_identity');
  end if;

  v_id := v_matches[1];
  select * into v_student from v2.students where id = v_id;

  v_token := encode(gen_random_bytes(32), 'hex');

  insert into v2.login_sessions (student_id, token_hash)
  values (v_id, v2.token_hash(v_token));

  insert into v2.login_events (student_id, attempted_name, success)
  values (v_id, left(coalesce(p_name, ''), 60), true);

  insert into v2.presence (student_id, grade, last_seen_at)
  values (v_id, v_student.grade, now())
  on conflict (student_id) do update set last_seen_at = now(), grade = excluded.grade;

  return jsonb_build_object(
    'token', v_token,
    'student_id', v_student.id,
    'display_name', v_student.display_name,
    'grade', v_student.grade
  );
end;
$$;

create or replace function v2.student_logout(p_token text)
returns void
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  update v2.login_sessions
     set revoked_at = now()
   where token_hash = v2.token_hash(p_token)
     and revoked_at is null;
end;
$$;

-- ---------------------------------------------------------------------------
-- Balance. Last write wins, compared on the device clock and revision the
-- change was made with. Never "the bigger number wins": hints take money away,
-- so the bigger number is often the older one.
-- ---------------------------------------------------------------------------
create or replace function v2.student_balance(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'grade', b.grade,
      'balance', b.balance,
      'updated_at', b.client_updated_at,
      'revision', b.revision
    ))
    from v2.balances b
    where b.student_id = v_student
  ), '[]'::jsonb);
end;
$$;

create or replace function v2.student_sync_balance(
  p_token             text,
  p_grade             integer,
  p_balance           bigint,
  p_client_updated_at timestamptz,
  p_revision          integer default 0
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_row     v2.balances%rowtype;
begin
  if p_grade is null or p_grade < 1 or p_grade > 6 then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  insert into v2.balances as b (
    student_id, grade, balance, client_updated_at, revision, updated_at
  )
  values (
    v_student, p_grade::smallint, greatest(coalesce(p_balance, 0), 0),
    coalesce(p_client_updated_at, now()), coalesce(p_revision, 0), now()
  )
  on conflict (student_id, grade) do update
    set balance = excluded.balance,
        client_updated_at = excluded.client_updated_at,
        revision = excluded.revision,
        updated_at = now()
    where (excluded.client_updated_at, excluded.revision)
        > (b.client_updated_at, b.revision);

  select * into v_row
  from v2.balances
  where student_id = v_student and grade = p_grade::smallint;

  return jsonb_build_object(
    'grade', v_row.grade,
    'balance', v_row.balance,
    'updated_at', v_row.client_updated_at,
    'revision', v_row.revision
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- One call, every board: a board per grade and one overall board, each row
-- tagged with its scope so the app can lay them out without a second request.
-- Only names and totals leave the server.
-- ---------------------------------------------------------------------------
create or replace function v2.leaderboard(p_token text, p_limit integer default 50)
returns table (
  scope        text,
  grade        smallint,
  rank         integer,
  student_id   uuid,
  display_name text,
  balance      bigint
)
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_limit   integer := least(greatest(coalesce(p_limit, 50), 1), 200);
begin
  perform v_student; -- authentication only; the boards are not personal

  return query
  with standing as (
    select s.id,
           s.grade,
           s.display_name,
           coalesce(b.balance, 0)::bigint as balance
    from v2.students s
    left join v2.balances b
      on b.student_id = s.id and b.grade = s.grade
    where s.retired_at is null
      and s.is_test = false
  ),
  by_grade as (
    select 'grade'::text as scope,
           standing.grade,
           row_number() over (
             partition by standing.grade
             order by standing.balance desc, standing.display_name
           )::integer as rank,
           standing.id,
           standing.display_name,
           standing.balance
    from standing
  ),
  overall as (
    select 'overall'::text as scope,
           standing.grade,
           row_number() over (
             order by standing.balance desc, standing.display_name
           )::integer as rank,
           standing.id,
           standing.display_name,
           standing.balance
    from standing
  )
  select g.scope, g.grade, g.rank, g.id, g.display_name, g.balance
  from by_grade g where g.rank <= v_limit
  union all
  select o.scope, o.grade, o.rank, o.id, o.display_name, o.balance
  from overall o where o.rank <= v_limit;
end;
$$;

-- ---------------------------------------------------------------- presence ---
create or replace function v2.student_heartbeat(p_token text)
returns void
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_grade   smallint;
begin
  select grade into v_grade from v2.students where id = v_student;
  insert into v2.presence (student_id, grade, last_seen_at)
  values (v_student, v_grade, now())
  on conflict (student_id) do update
    set last_seen_at = now(), grade = excluded.grade;
end;
$$;

create or replace function v2.online_students(p_token text)
returns table (student_id uuid, display_name text, grade smallint)
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  perform v2.auth_student(p_token);

  return query
  select s.id, s.display_name, s.grade
  from v2.presence p
  join v2.students s on s.id = p.student_id
  where p.last_seen_at > now() - interval '90 seconds'
    and s.retired_at is null
    and s.is_test = false
  order by s.grade, s.display_name;
end;
$$;

-- ------------------------------------------------------------------ content --
create or replace function v2.content_pack(
  p_token          text,
  p_schema_version integer default 1
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_pack    v2.content_packs%rowtype;
begin
  perform v_student;

  select * into v_pack
  from v2.content_packs
  where is_active
  limit 1;

  if v_pack.id is null then
    return null;
  end if;

  -- An app that speaks an older format keeps its cached pack instead of
  -- downloading something it cannot read.
  if v_pack.schema_version > p_schema_version then
    return null;
  end if;

  return jsonb_build_object(
    'version', v_pack.version,
    'label', v_pack.label,
    'schema_version', v_pack.schema_version,
    'published_at', v_pack.published_at,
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
        'unit', q.unit,
        'lesson', q.lesson,
        'difficulty', q.difficulty,
        'prompt', q.prompt,
        'options', q.options,
        'correct_index', q.correct_index,
        'explanation', q.explanation,
        'image_path', q.image_path
      ) order by q.grade, q.id)
      from v2.questions q
      where q.pack_id = v_pack.id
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

-- "Is there new content?" with no session, and without letting the app near
-- a table. Only the version number comes back; the pack itself needs a token.
create or replace function v2.pack_version()
returns jsonb
language sql
stable
security definer
set search_path = v2, extensions
as $$
  select coalesce((
    select jsonb_build_object(
      'version', p.version,
      'schema_version', p.schema_version,
      'label', p.label,
      'published_at', p.published_at
    )
    from v2.content_packs p
    where p.is_active
    limit 1
  ), jsonb_build_object('version', 0));
$$;

-- --------------------------------------------------------------- privileges ---- Helpers are internal. Postgres grants EXECUTE to PUBLIC on every new
-- function, so the revoke has to name PUBLIC, not just the API roles.
revoke all on function v2.norm_name(text) from public;
revoke all on function v2.norm_number(text) from public;
revoke all on function v2.token_hash(text) from public;

grant execute on function v2.student_login(text, text, text, integer) to anon, authenticated;
grant execute on function v2.student_logout(text) to anon, authenticated;
grant execute on function v2.student_balance(text) to anon, authenticated;
grant execute on function v2.student_sync_balance(text, integer, bigint, timestamptz, integer) to anon, authenticated;
grant execute on function v2.leaderboard(text, integer) to anon, authenticated;
grant execute on function v2.student_heartbeat(text) to anon, authenticated;
grant execute on function v2.online_students(text) to anon, authenticated;
grant execute on function v2.content_pack(text, integer) to anon, authenticated;
grant execute on function v2.pack_version() to anon, authenticated;

-- auth_student is internal: only the functions above call it.
revoke all on function v2.auth_student(text) from public;
