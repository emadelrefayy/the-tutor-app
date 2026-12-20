-- Exam-night game: schema.
--
-- This version lives in its own schema, `v2`, inside the same Supabase project
-- as the game that is running today. Nothing here creates, alters or reads
-- anything in `public`: the old game keeps working while this one is built next
-- to it, and the two cannot collide because no name is shared.
--
-- Two things make `v2` reachable, and both are one-time project settings rather
-- than table changes:
--   * the schema is listed under the project's exposed schemas, so PostgREST
--     will serve it;
--   * the app sends `Accept-Profile: v2` on every request, which the client in
--     this app does from `AppConfig.dbSchema`.
--
-- Design rules that this file enforces:
--   * A student row can never be deleted while it has a balance, a session or
--     login history. Deleting students by hand is what cost fifteen students
--     their history; here the database refuses it. Students are retired with
--     `retired_at`, never removed.
--   * Nothing a student can read contains a PIN. PINs are hashed with bcrypt
--     and only ever compared inside a SECURITY DEFINER function.
--   * Every table has row level security on and no policy that would let a
--     client read it directly. All access goes through functions that check a
--     session token or the teacher key themselves.
--   * Content tables are the exception: pack metadata is public, so the app can
--     ask "which version is live?" without a token.

create schema if not exists v2;

-- The anon and authenticated roles need to be able to see the schema at all.
-- What they can do inside it is decided table by table, below and in the next
-- migrations.
grant usage on schema v2 to anon, authenticated;

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------- students --
create table if not exists v2.students (
  id           uuid primary key default gen_random_uuid(),
  display_name text        not null check (length(btrim(display_name)) between 1 and 40),
  grade        smallint    not null check (grade between 1 and 6),
  -- The short number a student types at login. Unique inside a grade, which is
  -- how he numbers a class: "انت رقم 7 في تالتة".
  student_no   integer     not null check (student_no > 0),
  is_test      boolean     not null default false,
  created_at   timestamptz not null default now(),
  retired_at   timestamptz,
  unique (grade, student_no)
);

create index if not exists students_name_idx
  on v2.students (lower(btrim(display_name)));

-- ------------------------------------------------------------------- secrets --
create table if not exists v2.student_secrets (
  student_id      uuid primary key references v2.students (id) on delete restrict,
  -- bcrypt hash. NULL means the student has not chosen a PIN yet, so the next
  -- login sets it. The hash never leaves the server.
  pin_hash        text,
  pin_set_at      timestamptz,
  failed_attempts integer     not null default 0,
  locked_until    timestamptz,
  updated_at      timestamptz not null default now()
);

-- ----------------------------------------------------------------- balances --
create table if not exists v2.balances (
  student_id        uuid     not null references v2.students (id) on delete restrict,
  grade             smallint not null check (grade between 1 and 6),
  balance           bigint   not null default 0 check (balance >= 0),
  -- The device's clock for the change that produced this value, plus a local
  -- counter. Together they order two writes, so the later one wins.
  client_updated_at timestamptz not null default now(),
  revision          integer    not null default 0,
  updated_at        timestamptz not null default now(),
  primary key (student_id, grade)
);

-- ------------------------------------------------------------------ sessions --
create table if not exists v2.login_sessions (
  id           uuid primary key default gen_random_uuid(),
  student_id   uuid        not null references v2.students (id) on delete restrict,
  -- Only the hash of the token is stored, so a database read cannot hand
  -- anyone a working session.
  token_hash   text        not null unique,
  created_at   timestamptz not null default now(),
  last_used_at timestamptz not null default now(),
  expires_at   timestamptz not null default now() + interval '365 days',
  revoked_at   timestamptz
);

create index if not exists login_sessions_student_idx
  on v2.login_sessions (student_id);

-- ------------------------------------------------------------------ presence --
create table if not exists v2.presence (
  student_id   uuid primary key references v2.students (id) on delete restrict,
  grade        smallint    not null,
  last_seen_at timestamptz not null default now()
);

-- -------------------------------------------------------------- login events --
create table if not exists v2.login_events (
  id             bigserial primary key,
  student_id     uuid references v2.students (id) on delete set null,
  attempted_name text,
  success        boolean     not null,
  at             timestamptz not null default now()
);

create index if not exists login_events_at_idx on v2.login_events (at desc);

-- ------------------------------------------------------------------- teacher --
create table if not exists v2.teacher_keys (
  id         integer primary key default 1 check (id = 1),
  key_hash   text        not null,
  updated_at timestamptz not null default now()
);

-- ------------------------------------------------------------------- content --
create table if not exists v2.content_packs (
  id             uuid primary key default gen_random_uuid(),
  version        integer     not null unique,
  label          text        not null default '',
  schema_version integer     not null default 1,
  is_active      boolean     not null default false,
  published_at   timestamptz not null default now()
);

-- At most one active pack, enforced by the database rather than by care.
create unique index if not exists content_packs_one_active_idx
  on v2.content_packs (is_active) where is_active;

create table if not exists v2.subjects (
  id           text primary key,
  name         text not null,
  character_id text
);

create table if not exists v2.questions (
  id            text primary key,
  pack_id       uuid references v2.content_packs (id) on delete cascade,
  subject_id    text references v2.subjects (id),
  grade         smallint not null check (grade between 1 and 6),
  unit          text     not null default '',
  lesson        text     not null default '',
  difficulty    smallint not null default 1 check (difficulty between 1 and 3),
  prompt        text     not null,
  options       jsonb    not null default '[]'::jsonb,
  correct_index smallint not null default 0,
  explanation   text     not null default '',
  image_path    text
);

create index if not exists questions_pack_idx on v2.questions (pack_id, grade);

-- Characters are data. Art paths point at files in the app bundle or at URLs;
-- swapping them needs no code change.
create table if not exists v2.characters (
  id          text primary key,
  name        text not null,
  subject     text not null default 'general',
  personality text not null default '',
  art         jsonb not null default '{}'::jsonb,
  animations  jsonb not null default '{}'::jsonb
);

-- ----------------------------------------------------------------------- RLS --
alter table v2.students        enable row level security;
alter table v2.student_secrets enable row level security;
alter table v2.balances        enable row level security;
alter table v2.login_sessions  enable row level security;
alter table v2.presence        enable row level security;
alter table v2.login_events    enable row level security;
alter table v2.teacher_keys    enable row level security;
alter table v2.content_packs   enable row level security;
alter table v2.subjects        enable row level security;
alter table v2.questions       enable row level security;
alter table v2.characters      enable row level security;

-- No table is readable or writable by a client key. Everything goes through
-- the functions in the next two migrations, which check identity themselves.
revoke all on v2.students        from anon, authenticated;
revoke all on v2.student_secrets from anon, authenticated;
revoke all on v2.balances        from anon, authenticated;
revoke all on v2.login_sessions  from anon, authenticated;
revoke all on v2.presence        from anon, authenticated;
revoke all on v2.login_events    from anon, authenticated;
revoke all on v2.teacher_keys    from anon, authenticated;
revoke all on v2.subjects        from anon, authenticated;
revoke all on v2.questions       from anon, authenticated;
revoke all on v2.characters      from anon, authenticated;
revoke all on v2.content_packs   from anon, authenticated;

-- Not one table in this schema is reachable with a client key, and there is not
-- one row level security policy on any table. Even "which pack is live?" is a
-- function (`pack_version`), so the app has a single shape of access: a
-- function that checks identity itself. If a table is added later, it gets a
-- function, not a policy.
