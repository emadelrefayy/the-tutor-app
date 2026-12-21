-- ---------------------------------------------------------------------------
-- هدف النهاردة: نقاط الطالب في يوم اللعب الحالي.
--
-- القديمة كانت بتحسب الهدف على الجهاز (localStorage)، فأي مسح للتطبيق أو
-- تغيير موبايل كان بيصفّر الهدف، والرقم كان من الموبايل مش من اللعبة.
-- هنا اليوم هو يوم السيرفر نفسه (`v2.game_day()`)، وهو نفس اليوم اللي بيتختم
-- بيه كل سطر في `v2.attempts`، والنقاط مجموع اللي السيرفر نفسه حسبه.
--
-- الهدف نفسه إعداد على السيرفر (`daily_goal_points`)، فلو إيماد حب يغيّره
-- بعدين يتغيّر من غير بناء جديد. القيمة الافتراضية ٤٥ زي اللعبة القديمة.
-- ---------------------------------------------------------------------------

create or replace function v2.student_day(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student  uuid := v2.auth_student(p_token);
  v_day      date := v2.game_day();
  v_goal     integer := v2.setting_int('daily_goal_points', 45);
  v_points   bigint;
  v_answered integer;
  v_correct  integer;
begin
  select coalesce(sum(a.points), 0), count(*), count(*) filter (where a.correct)
    into v_points, v_answered, v_correct
  from v2.attempts a
  where a.student_id = v_student
    and a.day = v_day;

  return jsonb_build_object(
    'day',      v_day,
    'points',   v_points,
    'answered', v_answered,
    'correct',  v_correct,
    'goal',     v_goal,
    'done',     v_points >= v_goal
  );
end;
$$;

grant execute on function v2.student_day(text) to anon, authenticated;
