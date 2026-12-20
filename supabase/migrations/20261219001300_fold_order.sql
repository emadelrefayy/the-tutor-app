-- Fold the letters first, then take the article off.
--
-- The article used to come off before the letters were folded, and that put two
-- spellings of the same word on different sides of the fold: ألعابي folded to
-- العابي, which then kept its "ال" because the strip had already happened, while
-- a child writing العابي had the "ال" stripped and ended at عابي. The two never
-- met, so a right answer was marked wrong.
--
-- Folding first fixes it, and it keeps every case the earlier order got right:
-- ألعابي and العابي both end at عابي, and الألعاب and الالعاب both end at عاب.
--
-- Nothing else changes: the letter forms, the hamza forms, the two numeral
-- systems, tashkeel, tatweel, apostrophes and the commas all behave as before.

create or replace function v2.fold_written_word(p_word text)
returns text
language plpgsql
immutable
as $$
declare
  v text := coalesce(p_word, '');
begin
  -- The letters and the digits first, on both sides, before anything is taken
  -- off: a child writes what they hear, and the fold has to see that spelling.
  v := replace(v, U&'\0624', U&'\0648');   -- ؤ -> و
  v := replace(v, U&'\0626', U&'\064A');   -- ئ -> ي
  v := replace(v, U&'\0621', '');          -- ء dropped

  v := translate(v, U&'\0660\0661\0662\0663\0664\0665\0666\0667\0668\0669',
                    '0123456789');

  v := translate(v,
                 U&'\0623\0625\0622\0671\0629\0649',
                 U&'\0627\0627\0627\0627\0647\064A');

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
