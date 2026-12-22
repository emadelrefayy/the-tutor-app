-- سيشن جماعية متزامنة بتايمر.
-- التصميم الكامل في docs/sessions-design.md.
--
-- الفكرة: صاحب السيشن يعملها، الأسئلة تتختار وتتخزن بالـids وقت الإنشاء،
-- واللاعبين يدخلوا بكود، والبدء بيحصل لحظة واحدة للكل (started_at من السيرفر).
--
-- قرارات صاحب المشروع (٢٢ ديسمبر ٢٠٢٦):
-- - إحصائيات السيشن منفصلة عن اللعب الفردي.
-- - نقاط السيشن ليها رصيد لوحدها (مش بتتضاف لنقاط الفردي).
-- - فيه «ريماتش» بنفس الأسئلة.

create table if not exists v2.quiz_sessions (
  id               uuid primary key default gen_random_uuid(),
  code             text not null unique,
  host_student     uuid not null references v2.students(id),
  grade            smallint not null check (grade between 1 and 6),
  subject_key      text,
  question_count   int  not null check (question_count between 10 and 50),
  duration_seconds int  not null check (duration_seconds between 60 and 3600),
  status           text not null default 'lobby'
                   check (status in ('lobby', 'running', 'finished', 'canceled')),
  -- لو السيشن دي ريماتش، ده السيشن الأصلية (نفس الأسئلة بنفس الترتيب).
  source_session   uuid references v2.quiz_sessions(id),
  created_at       timestamptz not null default now(),
  started_at       timestamptz,
  ends_at          timestamptz,
  finished_at      timestamptz
);

create index if not exists quiz_sessions_host_idx on v2.quiz_sessions (host_student, created_at desc);
create index if not exists quiz_sessions_status_idx on v2.quiz_sessions (status, ends_at);

create table if not exists v2.session_players (
  session_id     uuid not null references v2.quiz_sessions(id) on delete cascade,
  student_id     uuid not null references v2.students(id),
  nickname       text not null,
  joined_at      timestamptz not null default now(),
  score          int not null default 0,
  correct_count  int not null default 0,
  answered_count int not null default 0,
  last_answer_at timestamptz,
  finished_at    timestamptz,
  primary key (session_id, student_id)
);

create table if not exists v2.session_questions (
  session_id  uuid not null references v2.quiz_sessions(id) on delete cascade,
  position    int  not null check (position between 1 and 50),
  question_id text not null,
  primary key (session_id, position),
  unique (session_id, question_id)
);

create table if not exists v2.session_answers (
  session_id   uuid not null,
  student_id   uuid not null,
  position     int  not null,
  chosen_index int,
  is_correct   boolean not null,
  answered_at  timestamptz not null default now(),
  primary key (session_id, student_id, position),
  foreign key (session_id, student_id)
    references v2.session_players (session_id, student_id) on delete cascade,
  foreign key (session_id, position)
    references v2.session_questions (session_id, position) on delete cascade
);

-- رصيد نقاط السيشن، منفصل تمامًا عن نقاط اللعب الفردي.
create table if not exists v2.session_points (
  student_id uuid primary key references v2.students(id),
  points     int not null default 0,
  sessions_played int not null default 0,
  wins       int not null default 0,
  updated_at timestamptz not null default now()
);

-- التطبيق مش بيقرا الجداول دي مباشرة؛ كل حاجة عبر دوال RPC زي باقي المشروع.
alter table v2.quiz_sessions     enable row level security;
alter table v2.session_players   enable row level security;
alter table v2.session_questions enable row level security;
alter table v2.session_answers   enable row level security;
alter table v2.session_points    enable row level security;
