-- The same fold, written out in plain Arabic letters instead of \XXXX escapes.
--
-- The escaped version was the right SQL, but the paste did not survive: the
-- server folded أ to ا and left ة, ى and the two numeral systems alone. Rather
-- than guess which escape got lost, this file says every replacement as the
-- letter itself, so there is nothing to mangle and a reader can see what it
-- does.
--
-- Order, which is the whole point: the letters and the digits first, then the
-- article. ألعابي and العابي must both end at عابي.

create or replace function v2.fold_written_word(p_word text)
returns text
language plpgsql
immutable
as $$
declare
  v text := coalesce(p_word, '');
begin
  -- The letter a child writes instead of the book's spelling.
  v := replace(v, 'أ', 'ا');
  v := replace(v, 'إ', 'ا');
  v := replace(v, 'آ', 'ا');
  v := replace(v, 'ٱ', 'ا');
  v := replace(v, 'ة', 'ه');
  v := replace(v, 'ى', 'ي');

  -- The hamza forms.
  v := replace(v, 'ؤ', 'و');
  v := replace(v, 'ئ', 'ي');
  v := replace(v, 'ء', '');

  -- ٣ and 3 are the same number.
  v := translate(v, '٠١٢٣٤٥٦٧٨٩', '0123456789');

  -- Then the article, twice if the word carries it twice.
  if v like 'الال%' then
    v := substr(v, 5);
  elsif v like 'ال%' then
    v := substr(v, 3);
  end if;

  return v;
end;
$$;

revoke all on function v2.fold_written_word(text) from public;
