-- The open list, as data.
--
-- Every policy Emad has not decided yet is a row in `game_settings` with
-- kind = 'provisional'. This migration adds two ways to look at that list and
-- one way to change a value without writing SQL:
--
--   select * from v2.open_decisions;          -- what is still open
--   select * from v2.teacher_settings(p_key); -- everything, with its value
--   select v2.teacher_set_setting(teacher_key, setting_key, value::jsonb, 'decided');
--
-- Setting a value to 'decided' is a record that he chose it, so a later change
-- is deliberate rather than a leftover default.

create or replace view v2.open_decisions as
select key,
       value,
       note as what_it_decides,
       updated_at
from v2.game_settings
where kind = 'provisional'
order by key;

revoke all on v2.open_decisions from anon, authenticated;

create or replace function v2.teacher_settings(p_key text)
returns table (
  key          text,
  value        jsonb,
  kind         text,
  what_it_decides text,
  updated_at   timestamptz
)
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  perform v2.assert_teacher(p_key);

  return query
  select g.key, g.value, g.kind, g.note, g.updated_at
  from v2.game_settings g
  order by (g.kind = 'provisional') desc, g.key;
end;
$$;

-- Change one policy value. The key must already exist: a typo would otherwise
-- create a setting nothing reads, which looks like a change that never took.
create or replace function v2.teacher_set_setting(
  p_teacher_key text,
  p_setting_key text,
  p_value       jsonb,
  p_kind        text default 'decided'
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_exists boolean;
  v_kind   text := coalesce(p_kind, 'decided');
begin
  perform v2.assert_teacher(p_teacher_key);

  if v_kind not in ('provisional', 'decided') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  select true into v_exists from v2.game_settings where key = p_setting_key;
  if v_exists is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  update v2.game_settings
     set value = p_value, kind = v_kind, updated_at = now()
   where key = p_setting_key;

  return jsonb_build_object('key', p_setting_key, 'value', p_value, 'kind', v_kind);
end;
$$;

grant execute on function v2.teacher_settings(text) to anon, authenticated;
grant execute on function v2.teacher_set_setting(text, text, jsonb, text) to anon, authenticated;
