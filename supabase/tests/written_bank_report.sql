-- The three matching tests, run against the live bank that is in the pack.
--
--   psql -h /tmp -p 55432 -U postgres -d game_test -v ON_ERROR_STOP=1 \
--        -f supabase/tests/written_bank_report.sql
--
-- "before" is the provisional folder that shipped in the written-answers
-- migration; "after" is the fold the audit specified. Both are measured here,
-- on the same 5,993 questions, so the change is a number and not an opinion.
--
-- The three tests:
--   T1  a reference answer matches itself
--   T2  every accepted alternative the bank lists matches the reference
--   T3  the reference typed the way a child types it (no diacritics, no
--       tatweel) matches the reference
--
-- Nothing here changes data. It reads the pack and prints counts and ids.

\set ON_ERROR_STOP on

create or replace function pg_temp.matches_old(p_accepted jsonb, p_answer text)
returns boolean
language sql
immutable
as $$
  select coalesce(v2.normalise_written(p_answer), '') <> ''
     and exists (
       select 1
         from jsonb_array_elements_text(coalesce(p_accepted, '[]'::jsonb)) as a(value)
        where v2.normalise_written(a.value) = v2.normalise_written(p_answer)
     );
$$;

do $$
declare
  r            record;
  i            integer;
  v_child      text;
  v_ids        text;
  n_total      integer := 0;
  n_self_old   integer := 0;
  n_self_new   integer := 0;
  n_alt        integer := 0;
  n_alt_old    integer := 0;
  n_alt_new    integer := 0;
  n_child      integer := 0;
  n_child_old  integer := 0;
  n_child_new  integer := 0;
  ids_self     text := '';
  ids_alt      text := '';
  ids_child    text := '';
  n_long       integer := 0;
  n_numbers    integer := 0;
  n_dup_mc     integer := 0;
begin
  for r in
    select id, accepted_answers, accepted_answers->>0 as ref
      from v2.questions
     where kind = 'written'
     order by id
  loop
    n_total := n_total + 1;

    -- T1: the reference against itself.
    if not pg_temp.matches_old(r.accepted_answers, r.ref) then
      n_self_old := n_self_old + 1;
    end if;
    if not v2.written_answer_matches(r.accepted_answers, r.ref) then
      n_self_new := n_self_new + 1;
      if length(ids_self) < 400 then ids_self := ids_self || r.id || ' '; end if;
    end if;

    -- T2: every alternative the bank lists, against the reference.
    for i in 1 .. greatest(jsonb_array_length(r.accepted_answers) - 1, 0) loop
      n_alt := n_alt + 1;
      if not pg_temp.matches_old(r.accepted_answers, r.accepted_answers->>i) then
        n_alt_old := n_alt_old + 1;
      end if;
      if not v2.written_answer_matches(r.accepted_answers, r.accepted_answers->>i) then
        n_alt_new := n_alt_new + 1;
        if length(ids_alt) < 400 then ids_alt := ids_alt || r.id || ' '; end if;
      end if;
    end loop;

    -- T3: the same answer typed without diacritics or tatweel.
    v_child := regexp_replace(r.ref, U&'[\064B-\0652\0670\0640]', '', 'g');
    if v_child <> r.ref then
      n_child := n_child + 1;
      if not pg_temp.matches_old(r.accepted_answers, v_child) then
        n_child_old := n_child_old + 1;
      end if;
      if not v2.written_answer_matches(r.accepted_answers, v_child) then
        n_child_new := n_child_new + 1;
        if length(ids_child) < 400 then ids_child := ids_child || r.id || ' '; end if;
      end if;
    end if;

    -- Data flags, not failures: answers that should not be typed at all.
    if array_length(regexp_split_to_array(btrim(r.ref), '\s+'), 1) >= 3 then
      n_long := n_long + 1;
    end if;
    if btrim(r.ref) ~ '^(واحد|واحدة|اثنان|اثنين|اثنتان|ثلاثة|ثلاث|أربعة|أربع|خمسة|خمس|ستة|ست|سبعة|سبع|ثمانية|ثماني|تسعة|تسع|عشرة|عشر|أحد عشر|احد عشر|اثنا عشر|عشرون|ثلاثون|أربعون|خمسون|ستون|سبعون|ثمانون|تسعون|مئة|مائة|مئتان|ألف|الف|مليون|صفر)$' then
      n_numbers := n_numbers + 1;
    end if;
  end loop;

  -- Multiple choice: two options that read the same after folding. They are
  -- graded by index, so this is information, not a bug in the matcher.
  select count(*) into n_dup_mc
    from (
      select q.id
        from v2.questions q
       cross join lateral (
         select array_agg(v2.fold_written(o.value, false) order by o.ord) as folded
           from jsonb_array_elements_text(q.options) with ordinality as o(value, ord)
       ) f
       where q.kind = 'choice'
         and f.folded is not null
         and (select count(distinct x) from unnest(f.folded) as x)
             < array_length(f.folded, 1)
    ) d;

  raise notice 'fill questions in the live pack: %', n_total;
  raise notice 'T1 reference vs itself      : before % failed, after % failed',
    n_self_old, n_self_new;
  raise notice 'T2 listed alternative vs ref: % pairs, before % failed, after % failed',
    n_alt, n_alt_old, n_alt_new;
  raise notice 'T3 typed without diacritics : % pairs, before % failed, after % failed',
    n_child, n_child_old, n_child_new;
  raise notice 'ids T1 still failing: %', coalesce(nullif(ids_self, ''), 'none');
  raise notice 'ids T2 still failing: %', coalesce(nullif(ids_alt, ''), 'none');
  raise notice 'ids T3 still failing: %', coalesce(nullif(ids_child, ''), 'none');
  raise notice 'data flag: answers of three words or more: %', n_long;
  raise notice 'data flag: answers that are spelled-out numbers: %', n_numbers;
  raise notice 'information: choice questions with two options identical after folding: %',
    n_dup_mc;
end;
$$;
