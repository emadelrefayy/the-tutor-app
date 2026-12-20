-- The fold also unifies the letter forms and the digits a child writes instead
-- of the book's.
--
-- أصحابي and اصحابي are the same answer, and so are مدرسة and مدرسه, and على
-- and علي as a word ending. The live game's own normalize does this, and the
-- audit recorded it as handled, so the server has to do it too: otherwise a
-- right answer typed plainly is marked wrong, which is exactly what must not
-- ship.
--
-- And ٣ and 3 are the same number: a phone keyboard offers both, so both are
-- accepted rather than holding three thousand questions that only differ in the
-- numeral system.
--
-- Nothing else changes: the article still comes off first, ؤ and ئ still fold,
-- ء is still dropped, tashkeel and tatweel still go, apostrophes are still
-- deleted, commas still separate words, and the two comparisons stay the same.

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

  -- ٣ and 3 are the same number.
  v := translate(v, U&'\0660\0661\0662\0663\0664\0665\0666\0667\0668\0669',
                    '0123456789');

  -- The letter forms a child types instead of the book's spelling.
  v := translate(v,
                 U&'\0623\0625\0622\0671\0629\0649',
                 U&'\0627\0627\0627\0627\0647\064A');
  return v;
end;
$$;

revoke all on function v2.fold_written_word(text) from public;
