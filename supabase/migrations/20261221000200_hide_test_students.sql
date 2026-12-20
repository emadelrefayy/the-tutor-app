-- Two things the app needs after the language column landed.
--
-- 1. The test student the screenshots sign in with must not appear in the
--    teacher's roster. The leaderboards already skip is_test; the roster did
--    not, so a student the teacher never added showed up in his list.
-- 2. Every app that already downloaded a pack only asks the server again when
--    the pack version goes up. The questions did not change version, so a phone
--    that had the old pack would keep it forever. Bumping the version is what
--    makes every device fetch the new one.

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

update v2.content_packs
   set version = version + 1
 where is_active;

select version, label
  from v2.content_packs
 where is_active;
