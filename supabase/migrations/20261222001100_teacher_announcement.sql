-- الداشبورد بيكتب الإعلان: المدرّس بس، بمفتاحه.
--
-- الشكل نفس اللعبة القديمة: إعلان واحد ظاهر في اللعبة (عنوان + نص + لينك
-- اختياري)، والأحدث هو اللي بيظهر. الفرق إن هنا بنحتفظ بالتاريخ كله في الجدول
-- (صف لكل إعلان)، والقراءة بتاخد الأحدث النشط بس — فاللي بيكتب إعلان جديد
-- بيقفل اللي قبله تلقائيًا.

-- ------------------------------------------------------------ الكتابة ----
-- عنوان + نص مطلوبين (النص ممكن يكون فاضي)، واللينك اختياري ولازم http/https.
create or replace function v2.teacher_set_announcement(
  p_key    text,
  p_title  text,
  p_body   text default '',
  p_link   text default null,
  p_active boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_title text := btrim(coalesce(p_title, ''));
  v_body  text := btrim(coalesce(p_body, ''));
  v_link  text := nullif(btrim(coalesce(p_link, '')), '');
  v_id    uuid;
begin
  perform v2.assert_teacher(p_key);

  if v_title = '' or length(v_title) > 120 then
    raise exception 'invalid_announcement' using errcode = 'P0001';
  end if;
  if length(v_body) > 2000 then
    raise exception 'invalid_announcement' using errcode = 'P0001';
  end if;
  -- نفس شرط الجدول، بس برسالة مفهومة بدل خطأ constraint.
  if v_link is not null and v_link !~* '^https?://[^[:space:]]+$' then
    raise exception 'invalid_link' using errcode = 'P0001';
  end if;

  -- إعلان واحد بس ظاهر: اللي قبله بيتقفل (الصفوف بتفضل في الجدول كتاريخ).
  if coalesce(p_active, true) then
    update v2.announcements set is_active = false where is_active;
  end if;

  insert into v2.announcements (title, body, link, is_active)
  values (v_title, v_body, v_link, coalesce(p_active, true))
  returning id into v_id;

  return jsonb_build_object(
    'id', v_id,
    'title', v_title,
    'body', v_body,
    'link', v_link,
    'is_active', coalesce(p_active, true),
    'published_at', (select published_at from v2.announcements where id = v_id)
  );
end;
$$;

grant execute on function v2.teacher_set_announcement(text, text, text, text, boolean)
  to anon, authenticated;

-- ---------------------------------------------------------- إيقاف الإعلان ----
-- «امسح الإعلان من اللعبة» من غير ما نمسح الصف: بيقفل النشط كله.
create or replace function v2.teacher_clear_announcement(p_key text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_n integer;
begin
  perform v2.assert_teacher(p_key);
  update v2.announcements set is_active = false where is_active;
  get diagnostics v_n = row_count;
  return jsonb_build_object('ok', true, 'closed', v_n);
end;
$$;

grant execute on function v2.teacher_clear_announcement(text) to anon, authenticated;

-- ------------------------------------------------- تاريخ الإعلانات للوحة ----
-- آخر ٢٠ إعلان (نشط ومقفول)، عشان المدرّس يشوف اللي كتبه.
create or replace function v2.teacher_announcements(p_key text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  perform v2.assert_teacher(p_key);

  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', a.id,
             'title', a.title,
             'body', a.body,
             'link', a.link,
             'is_active', a.is_active,
             'published_at', a.published_at
           ) order by a.published_at desc)
    from (
      select * from v2.announcements
       order by published_at desc
       limit 20
    ) a
  ), '[]'::jsonb);
end;
$$;

grant execute on function v2.teacher_announcements(text) to anon, authenticated;
