-- نقاط السؤال الصح: ١٥ لكل سؤال، مهما كانت صعوبته — زي اللعبة القديمة بالظبط.
--
-- الأرقام دي في جدول الإعدادات، والسيرفر هو اللي بيقراها وقت التصحيح
-- (`record_answer`)، فالموبايل مابيعرفش ولا بيقرر أي نقاط.
--
-- الملف ده بيغيّر الإعدادات بس. أي محاولة اتسجلت قبل كده مابتتغيرش: النقاط
-- القديمة بتفضل زي ما هي في دفتر النقاط.

insert into v2.game_settings (key, value, kind, note) values
  ('points_easy',   '15'::jsonb, 'decided', 'نقاط السؤال الصح (سهل) — ١٥ ثابت زي القديمة'),
  ('points_medium', '15'::jsonb, 'decided', 'نقاط السؤال الصح (متوسط) — ١٥ ثابت زي القديمة'),
  ('points_hard',   '15'::jsonb, 'decided', 'نقاط السؤال الصح (صعب) — ١٥ ثابت زي القديمة')
on conflict (key) do update
  set value = excluded.value,
      kind  = excluded.kind,
      note  = excluded.note;
