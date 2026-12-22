-- ============================================================
-- the-tutor — عدد الأسئلة لكل صف: v2.grade_counts(p_token)
-- ------------------------------------------------------------
-- الشاشة بتعرض جنب اسم كل صف عدد أسئلته، والأرقام بتيجي من الباكدج النشط
-- نفسه مش مكتوبة في التطبيق، فأي تحديث بنك يبان على طول.
--
-- الرد: [{ grade: 1..6, count: n }] — كل الصفوف، والصفر لو مفيش أسئلة.
-- مفيش أي بيانات طلاب ولا أي حاجة حساسة.
-- ============================================================

create or replace function v2.grade_counts(p_token text)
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

  select * into v_pack from v2.content_packs where is_active limit 1;
  if v_pack.id is null then
    return '[]'::jsonb;
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object('grade', g.grade, 'count', coalesce(q.n, 0))
                     order by g.grade)
    from generate_series(1, 6) as g(grade)
    left join (
      select q.grade, count(*) as n
      from v2.questions q
      where q.pack_id = v_pack.id
      group by q.grade
    ) q on q.grade = g.grade
  ), '[]'::jsonb);
end;
$$;

grant execute on function v2.grade_counts(text) to anon, authenticated;

select proname, pg_get_function_identity_arguments(oid) as args
from pg_proc
where pronamespace = 'v2'::regnamespace and proname = 'grade_counts';
