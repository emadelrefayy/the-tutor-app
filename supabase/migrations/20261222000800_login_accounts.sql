-- حساب الطالب الجديد: تسجيل من التطبيق (اسم + باسورد + صف + نوع مدرسة)،
-- والسيرفر يولّد رقم دخول من ٦ أرقام. الرقم ده بيتشاف في «أنا» في أي وقت،
-- فبيتخزن مشفّر بمفتاح (pin_enc) + هاش للبحث (login_no_hash) — مش hash بس.
--
-- الطلبة القدام (٣٣) بيتولّدلهم رقم دخول في نفس الترحيل، مربوط بنفس صف
-- الطالب، فالرصيد والسجل بيفضلوا زي ما هم، وأول دخول بيعيّنوا الباسورد.

-- ------------------------------------------------------------- الأعمدة ----
alter table v2.students
  add column if not exists login_no_hash text,
  add column if not exists school_type   text;

alter table v2.students
  drop constraint if exists students_school_type_chk;
alter table v2.students
  add constraint students_school_type_chk
  check (school_type is null or school_type in ('languages', 'government'));

create unique index if not exists students_login_no_hash_key
  on v2.students (login_no_hash)
  where login_no_hash is not null;

alter table v2.student_secrets
  add column if not exists password_hash text,
  add column if not exists pin_enc       bytea;

-- ------------------------------------------------------ مفتاح التشفير ----
-- جدول لوحده، مالوش أي grant، والدوال اللي جواه المخطط بس اللي بتقراه.
create table if not exists v2.app_secrets (
  key        text primary key,
  value      text not null,
  created_at timestamptz not null default now()
);

revoke all on table v2.app_secrets from public;

insert into v2.app_secrets (key, value)
values ('pin_key', replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''))
on conflict (key) do nothing;

create or replace function v2.pin_key()
returns text
language sql
stable
security definer
set search_path = v2, extensions
as $$
  select value from v2.app_secrets where key = 'pin_key';
$$;

revoke all on function v2.pin_key() from public;

-- ------------------------------------------------------ رقم دخول جديد ----
-- ٦ أرقام، فريد بين كل الطلبة، وبعيد عن الأرقام اللي بتتلبس (مفيش بادئ بصفر
-- عشان ما يتكتبش غلط على الباب).
create or replace function v2.new_login_no()
returns text
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_no text;
begin
  for i in 1..50 loop
    v_no := (floor(random() * 900000) + 100000)::int::text;
    if not exists (
      select 1 from v2.students s where s.login_no_hash = v2.token_hash(v_no)
    ) then
      return v_no;
    end if;
  end loop;
  raise exception 'login_no_space_exhausted';
end;
$$;

revoke all on function v2.new_login_no() from public;

-- --------------------------------------------------------------- تسجيل ----
create or replace function v2.student_sign_up(
  p_name        text,
  p_password    text,
  p_grade       integer,
  p_school_type text
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_name   text := v2.norm_name(p_name);
  v_pw     text := btrim(coalesce(p_password, ''));
  v_no     text;
  v_id     uuid;
  v_token  text;
  v_display text := btrim(coalesce(p_name, ''));
begin
  if v_name = '' or length(v_display) > 40
     or length(v_pw) < 4 or length(v_pw) > 40
     or p_grade is null or p_grade not between 1 and 6
     or p_school_type is null
     or p_school_type not in ('languages', 'government') then
    return jsonb_build_object('error', 'invalid_signup');
  end if;

  v_no := v2.new_login_no();

  insert into v2.students (display_name, grade, student_no, login_no_hash, school_type)
  values (
    v_display,
    p_grade,
    coalesce((select max(s.student_no) + 1 from v2.students s where s.grade = p_grade), 1),
    v2.token_hash(v_no),
    p_school_type
  )
  returning id into v_id;

  insert into v2.student_secrets (student_id, password_hash, pin_enc)
  values (v_id,
          crypt(v_pw, gen_salt('bf', 10)),
          pgp_sym_encrypt(v_no, v2.pin_key()));

  insert into v2.balances (student_id, grade, balance)
  values (v_id, p_grade, 0)
  on conflict (student_id, grade) do nothing;

  v_token := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  insert into v2.login_sessions (student_id, token_hash)
  values (v_id, v2.token_hash(v_token));

  insert into v2.login_events (student_id, attempted_name, success)
  values (v_id, left(v_display, 60), true);

  insert into v2.presence (student_id, grade, last_seen_at)
  values (v_id, p_grade, now())
  on conflict (student_id) do update set last_seen_at = now(), grade = excluded.grade;

  return jsonb_build_object(
    'token', v_token,
    'student_id', v_id,
    'display_name', v_display,
    'grade', p_grade,
    'school_type', p_school_type,
    'login_no', v_no
  );
end;
$$;

grant execute on function v2.student_sign_up(text, text, integer, text)
  to anon, authenticated;

-- --------------------------------------------------------------- دخول ----
-- الاسم + رقم الدخول + الباسورد. الطالب القديم (اللي لسه مالوش باسورد) بيعيّن
-- باسوره أول دخول، بنفس رقم الدخول اللي اتولّد له في الترحيل.
create or replace function v2.student_sign_in(
  p_name     text,
  p_login_no text,
  p_password text
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_name    text := v2.norm_name(p_name);
  v_no      text := btrim(coalesce(p_login_no, ''));
  v_pw      text := btrim(coalesce(p_password, ''));
  v_student v2.students%rowtype;
  v_secret  v2.student_secrets%rowtype;
  v_token   text;
begin
  if v_name = '' or v_no = '' or v_pw = '' then
    return jsonb_build_object('error', 'invalid_credentials');
  end if;

  select * into v_student
  from v2.students s
  where s.login_no_hash = v2.token_hash(v_no)
    and v2.norm_name(s.display_name) = v_name
    and s.retired_at is null;

  if v_student.id is null then
    insert into v2.login_events (attempted_name, success)
    values (left(coalesce(p_name, ''), 60), false);
    return jsonb_build_object('error', 'invalid_credentials');
  end if;

  insert into v2.student_secrets (student_id)
  values (v_student.id)
  on conflict (student_id) do nothing;

  select * into v_secret from v2.student_secrets where student_id = v_student.id;

  if v_secret.locked_until is not null and v_secret.locked_until > now() then
    insert into v2.login_events (student_id, attempted_name, success)
    values (v_student.id, left(coalesce(p_name, ''), 60), false);
    return jsonb_build_object('error', 'locked');
  end if;

  if v_secret.password_hash is null then
    -- أول دخول للطلبة القدام: بيعيّن باسوره دلوقتي.
    if length(v_pw) < 4 or length(v_pw) > 40 then
      return jsonb_build_object('error', 'weak_password');
    end if;
    update v2.student_secrets
       set password_hash = crypt(v_pw, gen_salt('bf', 10)),
           failed_attempts = 0,
           locked_until = null,
           updated_at = now()
     where student_id = v_student.id;
  elsif v_secret.password_hash <> crypt(v_pw, v_secret.password_hash) then
    update v2.student_secrets
       set failed_attempts = failed_attempts + 1,
           locked_until = case
                            when failed_attempts + 1 >= 5 then now() + interval '15 minutes'
                            else null
                          end,
           updated_at = now()
     where student_id = v_student.id;
    insert into v2.login_events (student_id, attempted_name, success)
    values (v_student.id, left(coalesce(p_name, ''), 60), false);
    return jsonb_build_object('error', 'invalid_credentials');
  else
    update v2.student_secrets
       set failed_attempts = 0, locked_until = null, updated_at = now()
     where student_id = v_student.id;
  end if;

  v_token := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  insert into v2.login_sessions (student_id, token_hash)
  values (v_student.id, v2.token_hash(v_token));

  insert into v2.login_events (student_id, attempted_name, success)
  values (v_student.id, left(coalesce(p_name, ''), 60), true);

  insert into v2.presence (student_id, grade, last_seen_at)
  values (v_student.id, v_student.grade, now())
  on conflict (student_id) do update set last_seen_at = now(), grade = excluded.grade;

  return jsonb_build_object(
    'token', v_token,
    'student_id', v_student.id,
    'display_name', v_student.display_name,
    'grade', v_student.grade,
    'school_type', v_student.school_type,
    'login_no', v_no
  );
end;
$$;

grant execute on function v2.student_sign_in(text, text, text)
  to anon, authenticated;

-- --------------------------------------------------------- بياناتي ----
-- صاحب الحساب بس: بيرجّع رقم الدخول مفكوك من التشفير عشان يظهر في «أنا».
create or replace function v2.my_account(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_row     v2.students%rowtype;
  v_no      text;
begin
  select * into v_row from v2.students where id = v_student;
  select pgp_sym_decrypt(pin_enc, v2.pin_key())
    into v_no
  from v2.student_secrets
  where student_id = v_student;

  return jsonb_build_object(
    'student_id', v_row.id,
    'display_name', v_row.display_name,
    'grade', v_row.grade,
    'school_type', v_row.school_type,
    'login_no', v_no
  );
end;
$$;

grant execute on function v2.my_account(text) to anon, authenticated;

-- ---------------------------------------------------- تغيير الباسورد ----
create or replace function v2.change_password(
  p_token      text,
  p_old        text,
  p_new        text
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_secret  v2.student_secrets%rowtype;
  v_old     text := btrim(coalesce(p_old, ''));
  v_new     text := btrim(coalesce(p_new, ''));
begin
  if length(v_new) < 4 or length(v_new) > 40 then
    return jsonb_build_object('error', 'weak_password');
  end if;

  select * into v_secret from v2.student_secrets where student_id = v_student;
  if v_secret.password_hash is null
     or v_secret.password_hash <> crypt(v_old, v_secret.password_hash) then
    return jsonb_build_object('error', 'invalid_credentials');
  end if;

  update v2.student_secrets
     set password_hash = crypt(v_new, gen_salt('bf', 10)),
         updated_at = now()
   where student_id = v_student;

  return jsonb_build_object('ok', true);
end;
$$;

grant execute on function v2.change_password(text, text, text) to anon, authenticated;

-- ------------------------------------------------------- ترحيل القدام ----
-- كل طالب موجود (مالوش رقم دخول) بيتولّد له رقم فريد، ويتخزن مشفّر + هاش.
-- صف الطالب ما بيتغيّرش، فالرصيد والسجل بيفضلوا عليه. المدرّس بيوزّع الأرقام
-- من الداشبورد، وأول دخول بيعيّن الباسورد.
do $$
declare
  r     record;
  v_no  text;
begin
  -- pgcrypto عايش في مخطط extensions، والبلوك ده بيشتغل من غير search_path
  -- بتاع الدوال، فبنظبطه هنا.
  perform set_config('search_path', 'v2, extensions, public', false);

  for r in
    select s.id from v2.students s
    where s.login_no_hash is null
    order by s.grade, s.student_no
  loop
    v_no := v2.new_login_no();

    update v2.students
       set login_no_hash = v2.token_hash(v_no)
     where id = r.id;

    insert into v2.student_secrets (student_id, pin_enc)
    values (r.id, pgp_sym_encrypt(v_no, v2.pin_key()))
    on conflict (student_id) do update
      set pin_enc = excluded.pin_enc,
          updated_at = now();
  end loop;
end;
$$;

-- ------------------------------------------------------- الداشبورد ----
-- المدرّس بيشوف رقم دخول كل طالب عشان يوزّعه. الدالة دي في مخطط المدرّس
-- (teacher) وبتتأكد من توكن المدرّس زي باقي دوال اللوحة.
create or replace function v2.teacher_login_numbers(p_token text, p_grade integer default null)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  -- نفس بوابة باقي دوال المدرّس: مفتاح المدرّس بس اللي بيعدّي.
  perform v2.assert_teacher(p_token);

  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'student_id', s.id,
             'display_name', s.display_name,
             'grade', s.grade,
             'student_no', s.student_no,
             'school_type', s.school_type,
             'login_no', case when sec.pin_enc is null then null
                              else pgp_sym_decrypt(sec.pin_enc, v2.pin_key()) end
           ) order by s.grade, s.student_no)
    from v2.students s
    left join v2.student_secrets sec on sec.student_id = s.id
    where s.retired_at is null
      and s.is_test = false
      and (p_grade is null or s.grade = p_grade)
  ), '[]'::jsonb);
end;
$$;

grant execute on function v2.teacher_login_numbers(text, integer) to anon, authenticated;
