-- لوحة الأدمن: الرصيد في النداء الواحد، تعديل بيانات الطالب، وتعيين الرصيد.
--
-- نفس أسلوب دوال اللوحة: SECURITY DEFINER + assert_teacher(p_key) اللي بيتحقق
-- من المفتاح في v2.teacher_keys. مفيش أي وصول مباشر للجداول من الـAPI.

-- ------------------------------------------------ الرصيد جوه النداء ----
-- نفس توقيع الدالة اللي التطبيق بينادي عليها بالحرف (student_id, display_name,
-- grade, student_no, balance, pin_set, last_seen_at) — الرصيد كان موجود
-- أصلًا هنا، والجملة دي بتضمن إن النسخة اللي على السيرفر هي دي.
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

grant execute on function v2.teacher_roster(text) to anon, authenticated;

-- ------------------------------------------------ تعديل بيانات الطالب ----
-- الاسم والصف ورقم الطالب. رقم الطالب فريد على مستوى المدرسة: لو بيتغيّر
-- لرقم موجود عند طالب تاني، الدالة بترفض ('student_no_taken').
-- ولو الصف اتغيّر، صف الرصيد بينتقل مع الطالب (نفس الرصيد، مش تصفير)، ولو
-- الطالب عنده رصيد في الصف الجديد بالفعل، الرصيدين بيتجمعوا في صف واحد.
create or replace function v2.teacher_update_student(
  p_key        text,
  p_student_id uuid,
  p_display_name text,
  p_grade      integer,
  p_student_no integer
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_name text := btrim(coalesce(p_display_name, ''));
  v_old  v2.students%rowtype;
  v_taken boolean;
begin
  perform v2.assert_teacher(p_key);

  if v_name = '' or length(v_name) > 40 then
    raise exception 'invalid_student' using errcode = 'P0001';
  end if;
  if p_grade is null or p_grade < 1 or p_grade > 6 then
    raise exception 'invalid_student' using errcode = 'P0001';
  end if;
  if p_student_no is null or p_student_no < 1 then
    raise exception 'invalid_student' using errcode = 'P0001';
  end if;

  select * into v_old from v2.students where id = p_student_id;
  if v_old.id is null then
    raise exception 'student_not_found' using errcode = 'P0001';
  end if;

  -- رقم الطالب: فريد على مستوى المدرسة (مش جوه الصف)، وبنفحص بس لو بيتغيّر.
  if p_student_no <> v_old.student_no then
    select exists (
      select 1 from v2.students s
       where s.student_no = p_student_no
         and s.id <> p_student_id
         and s.retired_at is null
    ) into v_taken;
    if v_taken then
      raise exception 'student_no_taken' using errcode = 'P0001';
    end if;
  end if;

  update v2.students
     set display_name = v_name,
         grade        = p_grade::smallint,
         student_no   = p_student_no
   where id = p_student_id;

  -- نقل الرصيد مع الطالب لو الصف اتغيّر.
  if p_grade::smallint <> v_old.grade then
    begin
      update v2.balances
         set grade = p_grade::smallint,
             revision = revision + 1,
             updated_at = now()
       where student_id = p_student_id
         and grade = v_old.grade;
    exception when unique_violation then
      -- عنده رصيد في الصف الجديد بالفعل: بنجمع الاتنين في صف واحد.
      insert into v2.balances (student_id, grade, balance, revision, updated_at)
      select student_id, p_grade::smallint, balance, revision + 1, now()
        from v2.balances
       where student_id = p_student_id and grade = v_old.grade
      on conflict (student_id, grade) do update
        set balance = v2.balances.balance + excluded.balance,
            revision = v2.balances.revision + 1,
            updated_at = now();
      delete from v2.balances
       where student_id = p_student_id and grade = v_old.grade;
    end;
  end if;

  return jsonb_build_object(
    'student_id', p_student_id,
    'display_name', v_name,
    'grade', p_grade,
    'student_no', p_student_no,
    'balance', coalesce((select b.balance from v2.balances b
                          where b.student_id = p_student_id and b.grade = p_grade), 0)
  );
end;
$$;

grant execute on function v2.teacher_update_student(text, uuid, text, integer, integer)
  to anon, authenticated;

-- ---------------------------------------------------- تعيين الرصيد ----
-- القيمة المطلقة (مش فرق)، وrevision بيزيد وupdated_at بيتغيّر عشان مزامنة
-- الطالب من الموبايل ما ترجعش الرصيد القديم.
create or replace function v2.teacher_set_balance(
  p_key        text,
  p_student_id uuid,
  p_grade      integer,
  p_balance    bigint
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_row v2.balances%rowtype;
begin
  perform v2.assert_teacher(p_key);

  if p_grade is null or p_grade < 1 or p_grade > 6 then
    raise exception 'invalid_student' using errcode = 'P0001';
  end if;
  if p_balance is null or p_balance < 0 then
    raise exception 'invalid_balance' using errcode = 'P0001';
  end if;
  if not exists (select 1 from v2.students s where s.id = p_student_id) then
    raise exception 'student_not_found' using errcode = 'P0001';
  end if;

  insert into v2.balances (student_id, grade, balance, revision, updated_at, client_updated_at)
  values (p_student_id, p_grade::smallint, p_balance, 1, now(), now())
  on conflict (student_id, grade) do update
    set balance          = excluded.balance,
        revision         = v2.balances.revision + 1,
        updated_at       = now(),
        client_updated_at = now()
  returning * into v_row;

  return jsonb_build_object(
    'student_id', v_row.student_id,
    'grade', v_row.grade,
    'balance', v_row.balance,
    'revision', v_row.revision,
    'updated_at', v_row.updated_at
  );
end;
$$;

grant execute on function v2.teacher_set_balance(text, uuid, integer, bigint)
  to anon, authenticated;
