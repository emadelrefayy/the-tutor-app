-- What the teacher screens read.
--
-- Two lists the dashboard needs and no student function can give it: this
-- week's points and attendance per student, and the honour entries waiting for
-- a decision. Both are read-only, and both check the teacher key themselves,
-- like every other function in this schema.
--
-- Nothing here is a second ranking. `teacher_week_board` adds up the same
-- `attempts` rows `weekly_board` adds up, with the same tie rule, so a student
-- cannot see one place on the phone and another in the dashboard.

create or replace function v2.teacher_week_board(
  p_key        text,
  p_week_start date default null
)
returns table (
  place        integer,
  student_id   uuid,
  display_name text,
  grade        smallint,
  week_points  bigint,
  days_played  integer,
  correct      integer,
  answered     integer
)
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_week date := coalesce(p_week_start, v2.game_week_start());
begin
  perform v2.assert_teacher(p_key);

  return query
  with standing as (
    select s.id,
           s.display_name,
           s.grade,
           coalesce((select sum(a.points) from v2.attempts a
                      where a.student_id = s.id and a.week_start = v_week), 0)::bigint as pts,
           coalesce((select count(*) from v2.attendance att
                      where att.student_id = s.id
                        and att.day between v_week and v_week + 6), 0)::integer as days,
           coalesce((select sum(att.correct) from v2.attendance att
                      where att.student_id = s.id
                        and att.day between v_week and v_week + 6), 0)::integer as correct_answers,
           coalesce((select sum(att.answered) from v2.attendance att
                      where att.student_id = s.id
                        and att.day between v_week and v_week + 6), 0)::integer as answered_count
    from v2.students s
    where s.retired_at is null
      and s.is_test = false
  )
  select rank() over (order by st.pts desc)::integer as place,
         st.id,
         st.display_name,
         st.grade,
         st.pts,
         st.days,
         st.correct_answers,
         st.answered_count
  from standing st
  order by 1, 3;
end;
$$;

create or replace function v2.teacher_honour_entries(p_key text)
returns table (
  entry_id            uuid,
  student_id          uuid,
  display_name        text,
  grade               smallint,
  achievement         text,
  kind                text,
  week_start          date,
  earned_at           timestamptz,
  expires_at          timestamptz,
  photo_status        text,
  photo_path          text,
  photo_submitted_at  timestamptz,
  consent_at          timestamptz,
  photo_reject_reason text
)
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  perform v2.assert_teacher(p_key);

  return query
  select h.id,
         h.student_id,
         s.display_name,
         h.grade,
         h.achievement,
         h.kind,
         h.week_start,
         h.earned_at,
         h.expires_at,
         h.photo_status,
         h.photo_path,
         h.photo_submitted_at,
         h.consent_at,
         h.photo_reject_reason
  from v2.honour_entries h
  join v2.students s on s.id = h.student_id
  where h.withdrawn_at is null
  -- A photo waiting for him comes first: that is the only entry that needs him.
  order by (h.photo_status = 'pending') desc, h.earned_at desc;
end;
$$;

grant execute on function v2.teacher_week_board(text, date) to anon, authenticated;
grant execute on function v2.teacher_honour_entries(text) to anon, authenticated;
