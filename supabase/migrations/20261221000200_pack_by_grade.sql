-- Three things that go together.
--
-- 1. The pack download was one call returning all 30,002 questions. It ran past
--    the API's statement timeout every time, so no phone ever got the server
--    bank and every phone stayed on the 169 questions shipped inside the app.
--    One grade is about 5,000 questions and 600 KB, which the server answers in
--    under two seconds, so the pack is now asked for one grade at a time — the
--    only grade a student plays.
-- 2. The test student used for screenshots must not appear in the teacher's
--    roster. The leaderboards already skip is_test; the roster did not.
-- 3. A phone only asks for a new pack when the version goes up, so the version
--    goes up here: that is what makes every device fetch the new shape.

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
    and s.is_test = false
  order by s.grade, s.student_no;
end;
$$;

-- The old shape has to go first: two functions with the same name and a
-- default argument would make every call ambiguous.
drop function if exists v2.content_pack(text, integer);

create or replace function v2.content_pack(
  p_token          text,
  p_schema_version integer default 1,
  p_grade          integer default null
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_pack    v2.content_packs%rowtype;
  v_grade   integer;
begin
  -- The grade is the student's own unless a caller names one, and a caller can
  -- never ask for a grade the student is not in: the answer would be another
  -- child's questions.
  select s.grade into v_grade from v2.students s where s.id = v_student;
  if p_grade is not null and p_grade <> v_grade then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  select * into v_pack
  from v2.content_packs
  where is_active
  limit 1;

  if v_pack.id is null then
    return null;
  end if;

  if v_pack.schema_version > p_schema_version then
    return null;
  end if;

  return jsonb_build_object(
    'version', v_pack.version,
    'label', v_pack.label,
    'schema_version', v_pack.schema_version,
    'published_at', v_pack.published_at,
    'grade', v_grade,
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
      ) order by q.id)
      from v2.questions q
      where q.pack_id = v_pack.id
        and q.grade = v_grade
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

grant execute on function v2.content_pack(text, integer, integer) to anon, authenticated;

update v2.content_packs
   set version = version + 1
 where is_active;

select version, label
  from v2.content_packs
 where is_active;
