-- Seed: the starter content, the same content that ships inside the app.
--
-- The bundled pack in assets/content/content_pack.json is the floor (a fresh
-- install plays with no network). This migration puts the same content on the
-- server as pack version 2, so the next content change is a new pack row and a
-- new set of questions, with no app build.
--
-- Characters are rows with art and animation paths in them. The four
-- characters are the avatars students pick; the art paths are named slots and
-- no image files ship with this repo yet. Adding the art is editing these jsonb
-- objects (or dropping files at the named paths), never editing Dart.

insert into v2.subjects (id, name, character_id) values
  ($q$english$q$, $q$إنجليزي$q$, $q$nour$q$),
  ($q$math$q$, $q$رياضيات$q$, $q$seif$q$),
  ($q$science$q$, $q$علوم$q$, $q$lina$q$),
  ($q$arabic$q$, $q$عربي$q$, $q$omar$q$),
  ($q$social_studies$q$, $q$دراسات$q$, $q$mariam$q$),
  ($q$art$q$, $q$رسم$q$, $q$ziad$q$)
on conflict (id) do update set name = excluded.name, character_id = excluded.character_id;

insert into v2.characters (id, name, subject, personality, art, animations) values
  ($q$roma$q$, $q$روما$q$, $q$general$q$, $q$$q$, $q${"idle": "assets/characters/roma_idle.png", "happy": "assets/characters/roma_happy.png", "sad": "assets/characters/roma_sad.png", "thinking": "assets/characters/roma_thinking.png", "celebrating": "assets/characters/roma_celebrating.png"}$q$::jsonb, $q${}$q$::jsonb),
  ($q$mouka$q$, $q$موكا$q$, $q$general$q$, $q$$q$, $q${"idle": "assets/characters/mouka_idle.png", "happy": "assets/characters/mouka_happy.png", "sad": "assets/characters/mouka_sad.png", "thinking": "assets/characters/mouka_thinking.png", "celebrating": "assets/characters/mouka_celebrating.png"}$q$::jsonb, $q${}$q$::jsonb),
  ($q$salim$q$, $q$سليم$q$, $q$general$q$, $q$$q$, $q${"idle": "assets/characters/salim_idle.png", "happy": "assets/characters/salim_happy.png", "sad": "assets/characters/salim_sad.png", "thinking": "assets/characters/salim_thinking.png", "celebrating": "assets/characters/salim_celebrating.png"}$q$::jsonb, $q${}$q$::jsonb),
  ($q$yahya$q$, $q$يحيى$q$, $q$general$q$, $q$$q$, $q${"idle": "assets/characters/yahya_idle.png", "happy": "assets/characters/yahya_happy.png", "sad": "assets/characters/yahya_sad.png", "thinking": "assets/characters/yahya_thinking.png", "celebrating": "assets/characters/yahya_celebrating.png"}$q$::jsonb, $q${}$q$::jsonb)
on conflict (id) do update set
  name = excluded.name,
  subject = excluded.subject,
  personality = excluded.personality,
  art = excluded.art,
  animations = excluded.animations;

insert into v2.content_packs (version, label, schema_version, is_active, published_at)
values (2, $q$الباكدج اللي جوه التطبيق (محتوى تجريبي، شخصيات بلا صور)$q$, 1, true, $q$2026-12-18T00:00:00Z$q$)
on conflict (version) do update set label = excluded.label, is_active = true;

-- The pack that was active before this one stays in the table but stops being
-- the live pack, so at most one pack is active.
update v2.content_packs set is_active = false where version <> 2;

insert into v2.questions (id, pack_id, subject_id, grade, unit, lesson, difficulty, prompt, options, correct_index, explanation, image_path)
select v.id, p.id, v.subject_id, v.grade, v.unit, v.lesson, v.difficulty, v.prompt, v.options, v.correct_index, v.explanation, v.image_path
from v2.content_packs p
cross join (values
  ($q$q-en-3-1$q$, $q$english$q$, 3, $q$1$q$, $q$1$q$, 1, $q$Choose the correct word: I ___ a student.$q$, $q$["am", "is", "are", "be"]$q$::jsonb, 0, $q$With I we use am.$q$, null),
  ($q$q-en-3-2$q$, $q$english$q$, 3, $q$1$q$, $q$2$q$, 2, $q$What is the plural of 'child'?$q$, $q$["childs", "children", "childes", "child"]$q$::jsonb, 1, $q$Child becomes children.$q$, null),
  ($q$q-ma-3-1$q$, $q$math$q$, 3, $q$1$q$, $q$1$q$, 1, $q$7 + 8 = ?$q$, $q$["13", "14", "15", "16"]$q$::jsonb, 2, $q$7 + 8 = 15.$q$, null),
  ($q$q-sc-4-1$q$, $q$science$q$, 4, $q$2$q$, $q$1$q$, 2, $q$Which part of the plant makes food?$q$, $q$["The root", "The leaf", "The stem", "The flower"]$q$::jsonb, 1, $q$Leaves make food using sunlight.$q$, null),
  ($q$q-ar-5-1$q$, $q$arabic$q$, 5, $q$1$q$, $q$1$q$, 1, $q$مرادف كلمة «سعيد»:$q$, $q$["حزين", "فرحان", "غاضب", "خائف"]$q$::jsonb, 1, $q$«فرحان» هي المرادف.$q$, null),
  ($q$q-so-6-1$q$, $q$social_studies$q$, 6, $q$1$q$, $q$1$q$, 3, $q$ما عاصمة مصر؟$q$, $q$["الإسكندرية", "القاهرة", "أسوان", "طنطا"]$q$::jsonb, 1, $q$القاهرة هي العاصمة.$q$, null)
) as v(id, subject_id, grade, unit, lesson, difficulty, prompt, options, correct_index, explanation, image_path)
where p.version = 2
on conflict (id) do update set
  pack_id = excluded.pack_id, subject_id = excluded.subject_id, grade = excluded.grade,
  unit = excluded.unit, lesson = excluded.lesson, difficulty = excluded.difficulty,
  prompt = excluded.prompt, options = excluded.options, correct_index = excluded.correct_index,
  explanation = excluded.explanation, image_path = excluded.image_path;
