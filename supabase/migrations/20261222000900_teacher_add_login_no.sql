-- طالب جديد بيضيفه المدرّس من اللوحة لازم ياخد رقم دخول زي الـ٣٣ القدام،
-- وإلا يبقى الوحيد اللي مش قادر يدخل التطبيق.
--
-- الدالة دي نفس teacher_add_student القديمة بالحرف، بزيادة حاجتين بس:
--   ١) بتولّد رقم لعبة من العدّاد وتخزنه مشفّر + هاش زي الترحيل.
--   ٢) بترجّعه في نفس الرد، فاللوحة بتعرضه على طول من غير ما تنادي دالة تانية.
--
-- لازم تتشغّل بعد login_accounts (لأنها بتستخدم new_login_no و pin_key).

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
  v_name  text := btrim(coalesce(p_name, ''));
  v_no    integer;
  v_login text;
  v_id    uuid;
begin
  perform v2.assert_teacher(p_key);

  if v_name = '' or length(v_name) > 40 then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_grade is null or p_grade < 1 or p_grade > 6 then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  -- نفس القفل الاستشاري: طالبين بيتضافوا في نفس الصف في نفس اللحظة
  -- ما ياخدوش نفس الرقم.
  perform pg_advisory_xact_lock(hashtext('student_no:' || p_grade::text));

  select coalesce(max(student_no), 0) + 1 into v_no
  from v2.students
  where grade = p_grade;

  insert into v2.students (display_name, grade, student_no)
  values (v_name, p_grade::smallint, v_no)
  returning id into v_id;

  -- رقم الدخول: هاش للبحث + نسخة مشفّرة تظهر للطالب وللمدرّس.
  v_login := v2.new_login_no();

  update v2.students
     set login_no_hash = v2.token_hash(v_login)
   where id = v_id;

  insert into v2.student_secrets (student_id, pin_enc)
  values (v_id, pgp_sym_encrypt(v_login, v2.pin_key()))
  on conflict (student_id) do update
    set pin_enc    = excluded.pin_enc,
        updated_at = now();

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
    'last_seen_at', null,
    'login_no', v_login
  );
end;
$$;

grant execute on function v2.teacher_add_student(text, text, integer) to anon, authenticated;
