-- The honour board.
--
-- Structure only. Which students qualify is a policy Emad has not chosen yet,
-- so nothing here decides it: entries are granted explicitly, and
-- `teacher_honour_candidates` lays the signals in front of him so he can pick.
-- `game_settings.honour_eligibility_rule` records the answer once he gives it,
-- and is 'manual' until then.
--
-- What the structure does fix, because these are not policy:
--   * an entry is public only while it is published, unexpired and not
--     withdrawn;
--   * a photo is private until the teacher approves it, and it lives on the
--     award card only: it is never a profile image and never carries over;
--   * a guardian's consent is a separate record from the teacher's review, and
--     a photo cannot be submitted without it;
--   * every photo decision is written to an audit table;
--   * withdrawing a photo clears its path, so the file can be deleted.

create table if not exists v2.honour_entries (
  id                uuid primary key default gen_random_uuid(),
  student_id        uuid     not null references v2.students (id) on delete restrict,
  grade             smallint not null,
  week_start        date     not null,
  kind              text     not null default 'achievement',
  -- The line on the card: "أتقن الكسور في تحدي الأسبوع".
  achievement       text     not null check (length(btrim(achievement)) between 1 and 160),
  earned_at         timestamptz not null default now(),
  expires_at        timestamptz not null,
  published         boolean  not null default true,
  withdrawn_at      timestamptz,
  created_by        text     not null default 'teacher',
  -- Photo state machine. 'none' means the card shows the avatar.
  photo_status      text     not null default 'none'
                    check (photo_status in ('none', 'pending', 'approved', 'rejected', 'withdrawn')),
  photo_path        text,
  photo_submitted_at timestamptz,
  photo_reviewed_at timestamptz,
  photo_reviewed_by text,
  photo_reject_reason text,
  -- Guardian permission for a real photo. Separate from the teacher's review.
  consent_at        timestamptz,
  consent_ref       text
);

create index if not exists honour_entries_week_idx
  on v2.honour_entries (week_start, grade);

alter table v2.honour_entries enable row level security;
revoke all on v2.honour_entries from anon, authenticated;

create table if not exists v2.honour_photo_events (
  id         bigserial primary key,
  entry_id   uuid        not null references v2.honour_entries (id) on delete restrict,
  student_id uuid        not null references v2.students (id) on delete restrict,
  event      text        not null
             check (event in ('consent_recorded', 'submitted', 'approved', 'rejected', 'withdrawn')),
  actor      text        not null,
  reason     text,
  at         timestamptz not null default now()
);

create index if not exists honour_photo_events_entry_idx
  on v2.honour_photo_events (entry_id, at desc);

alter table v2.honour_photo_events enable row level security;
revoke all on v2.honour_photo_events from anon, authenticated;

-- Characters get what the avatar picker needs. Art itself is data.
alter table v2.characters
  add column if not exists sort_order integer not null default 0;
alter table v2.characters
  add column if not exists is_selectable boolean not null default true;

-- ---------------------------------------------------------------------------
-- Reading the board: one board, every player, grouped by grade. Names, grade
-- and the achievement line. No ranks, no totals, no numbers.
-- ---------------------------------------------------------------------------
create or replace function v2.honour_board(p_token text)
returns table (
  student_id   uuid,
  display_name text,
  grade        smallint,
  achievement  text,
  kind         text,
  earned_at    timestamptz,
  expires_at   timestamptz,
  photo_url    text
)
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
begin
  perform v_student;

  return query
  select distinct on (h.student_id)
         h.student_id,
         s.display_name,
         h.grade,
         h.achievement,
         h.kind,
         h.earned_at,
         h.expires_at,
         case when h.photo_status = 'approved' then h.photo_path else null end
  from v2.honour_entries h
  join v2.students s on s.id = h.student_id
  where h.published
    and h.withdrawn_at is null
    and h.expires_at > now()
    and s.retired_at is null
    and s.is_test = false
  order by h.student_id, h.earned_at desc;
end;
$$;

-- The student's own entries, including a photo still waiting for review, so the
-- app can show "your photo is with your teacher".
create or replace function v2.student_honour(p_token text)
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
      'entry_id', h.id,
      'achievement', h.achievement,
      'kind', h.kind,
      'earned_at', h.earned_at,
      'expires_at', h.expires_at,
      'photo_status', h.photo_status,
      'photo_reject_reason', h.photo_reject_reason
    ) order by h.earned_at desc)
    from v2.honour_entries h
    where h.student_id = v_student
      and h.withdrawn_at is null
      and h.expires_at > now()
  ), '[]'::jsonb);
end;
$$;

-- ---------------------------------------------------------------------------
-- The teacher's side of the honour board.
-- ---------------------------------------------------------------------------
create or replace function v2.teacher_grant_honour(
  p_key         text,
  p_student_id  uuid,
  p_achievement text,
  p_kind        text default 'achievement',
  p_week_start  date default null
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_grade   smallint;
  v_week    date := coalesce(p_week_start, v2.game_week_start());
  v_days    integer := v2.setting_int('honour_entry_lifetime_days', 7);
  v_id      uuid;
begin
  perform v2.assert_teacher(p_key);

  select grade into v_grade from v2.students where id = p_student_id and retired_at is null;
  if v_grade is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  insert into v2.honour_entries (
    student_id, grade, week_start, kind, achievement, expires_at, created_by
  ) values (
    p_student_id, v_grade, v_week, coalesce(p_kind, 'achievement'),
    btrim(p_achievement), now() + make_interval(days => v_days), 'teacher'
  )
  returning id into v_id;

  return jsonb_build_object('entry_id', v_id, 'expires_at', now() + make_interval(days => v_days));
end;
$$;

-- The signals a decision needs, without making the decision. The rule itself is
-- `game_settings.honour_eligibility_rule` and is still open.
create or replace function v2.teacher_honour_candidates(
  p_key        text,
  p_week_start date default null
)
returns table (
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
  select s.id,
         s.display_name,
         s.grade,
         coalesce((select sum(a.points) from v2.attempts a
                    where a.student_id = s.id and a.week_start = v_week), 0)::bigint,
         coalesce((select count(*) from v2.attendance att
                    where att.student_id = s.id and att.day between v_week and v_week + 6), 0)::integer,
         coalesce((select sum(att.correct) from v2.attendance att
                    where att.student_id = s.id and att.day between v_week and v_week + 6), 0)::integer,
         coalesce((select sum(att.answered) from v2.attendance att
                    where att.student_id = s.id and att.day between v_week and v_week + 6), 0)::integer
  from v2.students s
  where s.retired_at is null and s.is_test = false
  order by s.grade, s.display_name;
end;
$$;

-- Guardian permission, recorded before any photo can be submitted.
create or replace function v2.teacher_record_consent(
  p_key      text,
  p_entry_id uuid,
  p_ref      text
)
returns void
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid;
begin
  perform v2.assert_teacher(p_key);

  update v2.honour_entries
     set consent_at = now(), consent_ref = nullif(btrim(coalesce(p_ref, '')), '')
   where id = p_entry_id
   returning student_id into v_student;

  if v_student is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  insert into v2.honour_photo_events (entry_id, student_id, event, actor, reason)
  values (p_entry_id, v_student, 'consent_recorded', 'teacher', p_ref);
end;
$$;

-- ---------------------------------------------------------------------------
-- The photo path, from the student's side.
-- ---------------------------------------------------------------------------
create or replace function v2.student_submit_honour_photo(
  p_token    text,
  p_entry_id uuid,
  p_path     text
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student  uuid := v2.auth_student(p_token);
  v_entry    v2.honour_entries%rowtype;
  v_cap      integer := v2.setting_int('honour_photo_attempts_per_week', 3);
  v_attempts integer;
begin
  select * into v_entry
  from v2.honour_entries
  where id = p_entry_id and student_id = v_student and withdrawn_at is null;

  if v_entry.id is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  -- The law needs the guardian's permission before the photo is collected, and
  -- the teacher's review is a separate gate.
  if v_entry.consent_at is null then
    raise exception 'consent_required' using errcode = 'P0001';
  end if;

  select count(*) into v_attempts
  from v2.honour_photo_events e
  where e.entry_id = p_entry_id and e.event = 'submitted';

  if v_attempts >= v_cap then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;

  if coalesce(btrim(p_path), '') = '' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  update v2.honour_entries
     set photo_status = 'pending',
         photo_path = btrim(p_path),
         photo_submitted_at = now(),
         photo_reviewed_at = null,
         photo_reviewed_by = null,
         photo_reject_reason = null
   where id = p_entry_id;

  insert into v2.honour_photo_events (entry_id, student_id, event, actor)
  values (p_entry_id, v_student, 'submitted', 'student');

  return jsonb_build_object('photo_status', 'pending');
end;
$$;

create or replace function v2.student_withdraw_honour_photo(
  p_token    text,
  p_entry_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_found   uuid;
begin
  update v2.honour_entries
     set photo_status = 'withdrawn',
         -- The path is cleared so the caller knows which file to delete. The
         -- file itself is storage's job; nothing points at it any more.
         photo_path = null,
         photo_reviewed_at = now()
   where id = p_entry_id and student_id = v_student
   returning id into v_found;

  if v_found is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  insert into v2.honour_photo_events (entry_id, student_id, event, actor)
  values (p_entry_id, v_student, 'withdrawn', 'student');

  return jsonb_build_object('photo_status', 'withdrawn');
end;
$$;

-- ---------------------------------------------------------------------------
-- The teacher's review. Nothing appears before this.
-- ---------------------------------------------------------------------------
create or replace function v2.teacher_review_honour_photo(
  p_key        text,
  p_entry_id   uuid,
  p_approve    boolean,
  p_reason     text default null
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid;
  v_status  text;
begin
  perform v2.assert_teacher(p_key);

  select student_id into v_student
  from v2.honour_entries
  where id = p_entry_id and photo_status = 'pending';

  if v_student is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  v_status := case when p_approve then 'approved' else 'rejected' end;

  update v2.honour_entries
     set photo_status = v_status,
         photo_reviewed_at = now(),
         photo_reviewed_by = 'teacher',
         photo_reject_reason = case when p_approve then null else btrim(coalesce(p_reason, '')) end,
         -- A rejected photo stops pointing at a file either.
         photo_path = case when p_approve then photo_path else null end
   where id = p_entry_id;

  insert into v2.honour_photo_events (entry_id, student_id, event, actor, reason)
  values (p_entry_id, v_student, v_status, 'teacher', p_reason);

  return jsonb_build_object('photo_status', v_status);
end;
$$;

grant execute on function v2.honour_board(text) to anon, authenticated;
grant execute on function v2.student_honour(text) to anon, authenticated;
grant execute on function v2.student_submit_honour_photo(text, uuid, text) to anon, authenticated;
grant execute on function v2.student_withdraw_honour_photo(text, uuid) to anon, authenticated;
grant execute on function v2.teacher_grant_honour(text, uuid, text, text, date) to anon, authenticated;
grant execute on function v2.teacher_honour_candidates(text, date) to anon, authenticated;
grant execute on function v2.teacher_record_consent(text, uuid, text) to anon, authenticated;
grant execute on function v2.teacher_review_honour_photo(text, uuid, boolean, text) to anon, authenticated;
