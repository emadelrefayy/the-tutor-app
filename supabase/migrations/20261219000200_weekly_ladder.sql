-- The weekly ladder, attendance and cups.
--
-- Points here come from `attempts` only. The balance on a student's phone is
-- never read by any function in this file: it is a practice number, not
-- evidence of anything. That is what keeps a reward from being forgeable.
--
-- Ties share a rank (`rank()`, not `row_number()`), so two students on the same
-- points sit in the same place instead of one beating the other by a
-- millisecond.

create or replace function v2.weekly_board(
  p_token      text,
  p_week_start date default null,
  p_limit      integer default 50
)
returns table (
  scope        text,
  grade        smallint,
  rank         integer,
  student_id   uuid,
  display_name text,
  points       bigint
)
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_week    date := coalesce(p_week_start, v2.game_week_start());
  v_limit   integer := least(greatest(coalesce(p_limit, 50), 1), 200);
begin
  perform v_student;

  return query
  with standing as (
    select s.id,
           s.grade,
           s.display_name,
           coalesce(sum(a.points), 0)::bigint as pts
    from v2.students s
    left join v2.attempts a
      on a.student_id = s.id and a.week_start = v_week
    where s.retired_at is null
      and s.is_test = false
    group by s.id, s.grade, s.display_name
  ),
  by_grade as (
    select 'grade'::text as scope,
           st.grade,
           -- Ordering by points alone is what makes equal points share a rank.
           rank() over (partition by st.grade order by st.pts desc)::integer as rnk,
           st.id,
           st.display_name,
           st.pts
    from standing st
  ),
  overall as (
    select 'overall'::text as scope,
           st.grade,
           rank() over (order by st.pts desc)::integer as rnk,
           st.id,
           st.display_name,
           st.pts
    from standing st
  )
  select g.scope, g.grade, g.rnk, g.id, g.display_name, g.pts
  from by_grade g where g.rnk <= v_limit
  union all
  select o.scope, o.grade, o.rnk, o.id, o.display_name, o.pts
  from overall o where o.rnk <= v_limit
  -- Ties share a place; the name only decides the order they are listed in.
  order by 1, 2, 3, 5;
end;
$$;

-- What one student should see about their own week: points, how many days they
-- showed up, where they sit inside their grade, and the next medal.
create or replace function v2.student_week(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student  uuid := v2.auth_student(p_token);
  v_week     date := v2.game_week_start();
  v_points   bigint;
  v_answered integer;
  v_correct  integer;
  v_days     integer;
  v_grade    smallint;
  v_place    integer;
  v_thresholds jsonb := v2.setting_json('weekly_medal_thresholds');
  v_medals   jsonb;
  v_next     integer;
begin
  select grade into v_grade from v2.students where id = v_student;

  select coalesce(sum(a.points), 0), count(*), count(*) filter (where a.correct)
    into v_points, v_answered, v_correct
  from v2.attempts a
  where a.student_id = v_student and a.week_start = v_week;

  select count(*) into v_days
  from v2.attendance att
  where att.student_id = v_student
    and att.day between v_week and v_week + 6;

  -- Rank inside the grade, same rule as the board: equal points share a place.
  select g.rnk into v_place
  from (
    select st.id,
           rank() over (order by st.pts desc)::integer as rnk
    from (
      select s.id, s.display_name,
             coalesce((select sum(a.points) from v2.attempts a
                        where a.student_id = s.id and a.week_start = v_week), 0) as pts
      from v2.students s
      where s.retired_at is null and s.is_test = false and s.grade = v_grade
    ) st
  ) g
  where g.id = v_student;

  -- Which medal thresholds this week has reached.
  select coalesce(jsonb_agg(t.threshold order by t.threshold), '[]'::jsonb)
    into v_medals
  from (
    select (jsonb_array_elements_text(v_thresholds))::integer as threshold
  ) t
  where t.threshold <= v_points;

  select min(t.threshold) into v_next
  from (
    select (jsonb_array_elements_text(v_thresholds))::integer as threshold
  ) t
  where t.threshold > v_points;

  return jsonb_build_object(
    'week_start', v_week,
    'points', v_points,
    'answered', v_answered,
    'correct', v_correct,
    'days_played', v_days,
    'grade_rank', v_place,
    'medals', v_medals,
    'next_medal_at', v_next,
    'next_medal_in', case when v_next is null then null else v_next - v_points end
  );
end;
$$;

-- Days played, streaks and stars. A star is for turning up, not for winning.
create or replace function v2.student_attendance(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student   uuid := v2.auth_student(p_token);
  v_today     date := v2.game_day();
  v_days      integer;
  v_streak    integer := 0;
  v_best      integer := 0;
  v_run       integer := 0;
  v_prev      date;
  v_star_days integer := v2.setting_int('star_streak_days', 5);
  v_row       record;
begin
  select count(*) into v_days from v2.attendance where student_id = v_student;

  -- Best run of consecutive days, walking the history oldest first.
  for v_row in
    select day from v2.attendance
    where student_id = v_student
    order by day
  loop
    if v_prev is not null and v_row.day = v_prev + 1 then
      v_run := v_run + 1;
    else
      v_run := 1;
    end if;
    v_best := greatest(v_best, v_run);
    v_prev := v_row.day;
  end loop;

  -- Current run: only counts if it reaches today or yesterday.
  select max(day) into v_prev from v2.attendance where student_id = v_student;
  if v_prev is not null and v_prev >= v_today - 1 then
    for v_row in
      select day from v2.attendance
      where student_id = v_student and day <= v_prev
      order by day desc
    loop
      if v_streak = 0 then
        v_streak := 1;
      elsif v_row.day = v_prev - 1 then
        v_streak := v_streak + 1;
      else
        exit;
      end if;
      v_prev := v_row.day;
    end loop;
  end if;

  return jsonb_build_object(
    'days_played', v_days,
    'current_streak', v_streak,
    'best_streak', v_best,
    'star_days', v_star_days,
    'stars', case when v_star_days > 0 then v_best / v_star_days else 0 end
  );
end;
$$;

-- Cups are lifetime progress, measured only from scored attempts. The existing
-- balances on the old system are not a source: to count them they would have to
-- be imported as validated rows, not read from devices.
create or replace function v2.student_cups(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student    uuid := v2.auth_student(p_token);
  v_points     bigint;
  v_thresholds jsonb := v2.setting_json('cup_thresholds');
  v_earned     jsonb;
  v_next       integer;
begin
  select coalesce(sum(a.points), 0) into v_points
  from v2.attempts a
  where a.student_id = v_student;

  select coalesce(jsonb_agg(t.threshold order by t.threshold), '[]'::jsonb)
    into v_earned
  from (
    select (jsonb_array_elements_text(v_thresholds))::integer as threshold
  ) t
  where t.threshold <= v_points;

  select min(t.threshold) into v_next
  from (
    select (jsonb_array_elements_text(v_thresholds))::integer as threshold
  ) t
  where t.threshold > v_points;

  return jsonb_build_object(
    'lifetime_points', v_points,
    'cups', v_earned,
    'next_cup_at', v_next,
    'next_cup_in', case when v_next is null then null else v_next - v_points end
  );
end;
$$;

grant execute on function v2.weekly_board(text, date, integer) to anon, authenticated;
grant execute on function v2.student_week(text) to anon, authenticated;
grant execute on function v2.student_attendance(text) to anon, authenticated;
grant execute on function v2.student_cups(text) to anon, authenticated;
