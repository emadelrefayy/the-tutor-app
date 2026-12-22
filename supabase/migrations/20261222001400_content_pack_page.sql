-- ============================================================
-- the-tutor — تحميل المحتوى على دفعات: v2.content_pack_page(...)
-- ------------------------------------------------------------
-- المشكلة: `content_pack` بترجّع الصف كله في رد واحد (~5.8 ميجا لصف ٥)،
-- وده بيفشل على نت موبايل. الدالة دي بترجّع نفس الباكدج بس صفحة صفحة.
--
-- مفيش أي دالة موجودة اتلمست: `content_pack` زي ما هي، والدالة دي جديدة
-- جانبها. التطبيق بيجرّبها، ولو مش موجودة بيرجع للنداء القديم.
--
-- كل صفحة بترجّع: version, label, schema_version, published_at, grade,
-- subjects, characters (مرة واحدة في أول صفحة) + questions (الصفحة) +
-- total, offset, limit, has_more.
-- ============================================================

create or replace function v2.content_pack_page(
  p_token          text,
  p_schema_version integer default 1,
  p_grade          integer default null,
  p_offset         integer default 0,
  p_limit          integer default 1000
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_pack    v2.content_packs%rowtype;
  v_total   integer;
  v_rows    jsonb;
  v_off     integer := greatest(coalesce(p_offset, 0), 0);
  v_lim     integer := least(greatest(coalesce(p_limit, 1000), 1), 5000);
  v_first   boolean := coalesce(p_offset, 0) = 0;
begin
  perform v_student;

  select * into v_pack from v2.content_packs where is_active limit 1;
  if v_pack.id is null then
    return null;
  end if;
  if v_pack.schema_version > p_schema_version then
    return null;
  end if;

  select count(*) into v_total
  from v2.questions q
  where q.pack_id = v_pack.id
    and (p_grade is null or q.grade = p_grade);

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', q.id,
           'subject_id', q.subject_id,
           'grade', q.grade,
           'term', q.term,
           'unit', q.unit,
           'lesson', q.lesson,
           'difficulty', q.difficulty,
           'prompt', q.prompt,
           'options', q.options,
           'correct_index', q.correct_index,
           'kind', q.kind,
           'accepted_answers', q.accepted_answers,
           'lang', q.lang,
           'explanation', q.explanation,
           'image_path', q.image_path
         ) order by q.grade, q.id), '[]'::jsonb)
    into v_rows
  from (
    select *
    from v2.questions q
    where q.pack_id = v_pack.id
      and (p_grade is null or q.grade = p_grade)
    order by q.grade, q.id
    offset v_off limit v_lim
  ) q;

  return jsonb_build_object(
    'version', v_pack.version,
    'label', v_pack.label,
    'schema_version', v_pack.schema_version,
    'published_at', v_pack.published_at,
    'grade', p_grade,
    'subjects', case when v_first then coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', s.id, 'name', s.name, 'character_id', s.character_id
      ) order by s.id)
      from v2.subjects s
    ), '[]'::jsonb) else '[]'::jsonb end,
    'characters', case when v_first then coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', c.id, 'name', c.name, 'subject', c.subject,
        'personality', c.personality, 'art', c.art, 'animations', c.animations
      ) order by c.id)
      from v2.characters c
    ), '[]'::jsonb) else '[]'::jsonb end,
    'questions', v_rows,
    'total', v_total,
    'offset', v_off,
    'limit', v_lim,
    'has_more', v_off + jsonb_array_length(v_rows) < v_total
  );
end;
$$;

grant execute on function v2.content_pack_page(text, integer, integer, integer, integer)
  to anon, authenticated;

-- للتأكد:
select proname, pg_get_function_identity_arguments(oid) as args
from pg_proc
where pronamespace = 'v2'::regnamespace
  and proname in ('content_pack', 'content_pack_page')
order by proname;
