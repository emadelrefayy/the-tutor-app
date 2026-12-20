-- Which language each question is written in.
--
-- The two banks were merged into one subject on purpose: a grade must not show
-- two maths subjects. What was lost in that merge is the language, and the
-- school type needs it: a language school studies maths and science in English,
-- a government school in Arabic.
--
-- The value is read off the question id, which names the file it came from. No
-- row is guessed: the ids below are the only shapes in the bank.
--
--   G4T1-MATH-001   maths, English medium
--   G4T1-SC-001     science, English medium
--   G4T1-EN-001     English subject
--   G4T1-AR-001     Arabic subject
--   G4T1-RE-001     religious education
--   G4T1-SS-001     social studies
--   G4T1-ICT-001    ICT (Arabic, with English terms inline)
--   g1-me-u10-q001  maths, English medium
--   g1-men-u10-q001 maths, English medium
--   g1-ma-u12-q001  maths, Arabic
--   g1-math-u1-q001 maths, Arabic
--   g1-en-u1-q001   English subject
--   g1-ar-u1-q001   Arabic subject
--   g1-sci-u1-q001  science, Arabic
--   g1-ss-u1-q001   social studies
--   g1-rel-u1-q001  religious education
--   g1-isl-u1-q001  religious education
--   g1-is-u1-q001   religious education
--   g1-ict-u1-q001  ICT
--   q-en-1-1        English subject (seed pack)
--
-- Everything not listed as English is Arabic. ICT questions carry English terms
-- inside Arabic sentences, so they stay Arabic: the sentence a child reads is
-- Arabic.

alter table v2.questions add column if not exists lang text;

update v2.questions
   set lang = case
     when id ~* '^g[0-9]+t[0-9]+-(math|sc|en)-' then 'en'
     when id ~* '^g[0-9]+-(men|me|en)-'         then 'en'
     when id ~* '^q-en-'                        then 'en'
     else 'ar'
   end
 where lang is null;

alter table v2.questions alter column lang set default 'ar';

alter table v2.questions alter column lang set not null;

alter table v2.questions drop constraint if exists questions_lang_check;

alter table v2.questions
  add constraint questions_lang_check check (lang in ('ar', 'en'));

create index if not exists questions_lang_idx
  on v2.questions (subject_id, grade, lang, term);

comment on column v2.questions.lang is
  'ar or en: the language the question itself is written in. Read from the id, never guessed.';

-- The pack the app downloads carried no term, no kind and no accepted answers,
-- so every downloaded question arrived as "term 2, multiple choice": written
-- questions were lost and term one looked empty. The language goes in the same
-- place, so a downloaded pack and the bundled one carry the same fields.
create or replace function v2.content_pack(
  p_token          text,
  p_schema_version integer default 1
)
returns jsonb
language plpgsql
security definer
set search_path = v2, extensions
as $$
declare
  v_student uuid := v2.auth_student(p_token);
  v_pack    v2.content_packs%rowtype;
begin
  perform v_student;

  select * into v_pack
  from v2.content_packs
  where is_active
  limit 1;

  if v_pack.id is null then
    return null;
  end if;

  if v_pack.schema_version > p_schema_version then
    return null;
  end if;

  return jsonb_build_object(
    'version', v_pack.version,
    'label', v_pack.label,
    'schema_version', v_pack.schema_version,
    'published_at', v_pack.published_at,
    'subjects', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', s.id, 'name', s.name, 'character_id', s.character_id
      ) order by s.id)
      from v2.subjects s
    ), '[]'::jsonb),
    'questions', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', q.id,
        'subject_id', q.subject_id,
        'grade', q.grade,
        'term', q.term,
        'unit', q.unit,
        'lesson', q.lesson,
        'difficulty', q.difficulty,
        'prompt', q.prompt,
        'options', q.options,
        'correct_index', q.correct_index,
        'kind', q.kind,
        'accepted_answers', q.accepted_answers,
        'lang', q.lang,
        'explanation', q.explanation,
        'image_path', q.image_path
      ) order by q.grade, q.id)
      from v2.questions q
      where q.pack_id = v_pack.id
    ), '[]'::jsonb),
    'characters', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', c.id,
        'name', c.name,
        'subject', c.subject,
        'personality', c.personality,
        'art', c.art,
        'animations', c.animations
      ) order by c.id)
      from v2.characters c
    ), '[]'::jsonb)
  );
end;
$$;
