-- The written-answer fold, exactly as the audit of the live game specified.
--
-- One fold, applied identically to both sides: the reference answer and what
-- the child typed go through the same function, never one side only.
--
--   0. tashkeel and tatweel come off both sides first, before anything else:
--      a child typing ذنبه for ذَنَبُهُ is right, and the live game already
--      does this
--   1. a leading ال is stripped from each word, before the hamza fold, twice
--      for a double article (الالكتاب)
--   2. hamza fold: ؤ becomes و, ئ becomes ي, and ء is dropped
--   3. apostrophes are deleted, not turned into spaces
--   4. a comma between two digits is a thousands separator and is deleted;
--      any other comma separates words
--   5. plus, minus, equals, less than and greater than stay as themselves
--   6. a reference is accepted with its parentheticals removed, and split on a
--      slash and on " أو " into separate accepted answers
--   7. if the fold empties an answer that was not empty, the raw trimmed
--      string is used instead
--
-- Then every pair is compared twice: article-insensitive with spaces
-- significant, and space-insensitive. Either one matching is a match.
--
-- Multiple choice and true/false are NOT compared as text anywhere: they are
-- graded by option index, so two options that read the same after folding
-- cannot make the wrong one look right.

create or replace function v2.fold_written_word(p_word text)
returns text
language plpgsql
immutable
as $$
declare
  v text := coalesce(p_word, '');
begin
  -- The article comes off first, before the hamza fold, twice if the word
  -- carries it twice.
  if v like 'الال%' then
    v := substr(v, 5);
  elsif v like 'ال%' then
    v := substr(v, 3);
  end if;

  v := replace(v, U&'\0624', U&'\0648');   -- ؤ -> و
  v := replace(v, U&'\0626', U&'\064A');   -- ئ -> ي
  v := replace(v, U&'\0621', '');          -- ء dropped
  return v;
end;
$$;

create or replace function v2.fold_written(p_text text, p_keep_spaces boolean)
returns text
language plpgsql
immutable
as $$
declare
  v_raw   text := btrim(coalesce(p_text, ''));
  v_text  text;
  v_words text[];
  v_out   text;
begin
  if v_raw = '' then
    return '';
  end if;

  -- Tashkeel and tatweel come off first, on both sides: a child typing
  -- ذنبه for ذَنَبُهُ is right.
  v_text := regexp_replace(v_raw, U&'[\064B-\0652\0670\0640]', '', 'g');

  -- Apostrophes are deleted, not turned into spaces.
  v_text := replace(v_text, '''', '');
  v_text := replace(v_text, U&'\2019', '');
  v_text := replace(v_text, U&'\2018', '');

  -- A comma between two digits is a thousands separator: 1,000 reads 1000.
  v_text := regexp_replace(v_text, '([0-9]),([0-9])', '\1\2', 'g');
  -- Any other comma separates words.
  v_text := replace(v_text, U&'\060C', ' ');
  v_text := replace(v_text, ',', ' ');

  v_words := regexp_split_to_array(btrim(v_text), '\s+');
  select string_agg(v2.fold_written_word(w),
                    case when p_keep_spaces then ' ' else '' end)
    into v_out
    from unnest(v_words) as w
   where w <> '';

  v_out := coalesce(v_out, '');
  -- A fold that empties a non-empty answer has nothing to compare, so the raw
  -- trimmed text is used instead.
  if v_out = '' then
    return v_raw;
  end if;
  return v_out;
end;
$$;

-- One reference can stand for several answers: "(الكلب) / الكلاب أو كلب".
create or replace function v2.expand_written(p_text text)
returns setof text
language sql
immutable
as $$
  with no_parens as (
    select btrim(regexp_replace(coalesce(p_text, ''), '\([^)]*\)', '', 'g')) as t
  ),
  parts as (
    select btrim(part) as part
      from no_parens,
           unnest(regexp_split_to_array(no_parens.t, '\s*/\s*|\s+أو\s+')) as part
  )
  select part from parts where part <> '';
$$;

create or replace function v2.written_answer_matches(p_accepted jsonb, p_answer text)
returns boolean
language sql
immutable
as $$
  -- Both sides go through the same fold, and both sides are expanded the same
  -- way: a reference that reads "الكلب / الكلاب" must accept itself, and the
  -- child's side is never treated more strictly than the reference.
  with candidates as (
    select v2.expand_written(value) as piece
      from jsonb_array_elements_text(coalesce(p_accepted, '[]'::jsonb)) as a(value)
  ),
  answers as (
    select v2.expand_written(coalesce(p_answer, '')) as piece
  )
  select btrim(coalesce(p_answer, '')) <> ''
     and exists (
       select 1
         from candidates c
         join answers an on true
        where v2.fold_written(c.piece, true)
                = v2.fold_written(an.piece, true)
           or v2.fold_written(c.piece, false)
                = v2.fold_written(an.piece, false)
     );
$$;

-- The old provisional folder is kept, revoked, so the report can measure what
-- the change did instead of trusting a memory of it.
revoke all on function v2.normalise_written(text) from public;

-- The fold and its helpers are internal: the two submit doors are the only way
-- in, and they call written_answer_matches themselves.
revoke all on function v2.fold_written_word(text) from public;
revoke all on function v2.fold_written(text, boolean) from public;
revoke all on function v2.expand_written(text) from public;
revoke all on function v2.written_answer_matches(jsonb, text) from public;
