-- وسم جودة لكل سؤال: verified / legacy / rejected.
-- القاعدة: verified = عدّى كل البوابات · legacy = مش قابل للتحقق ومش معروف إنه غلط · rejected = عيب مؤكد.
-- مفيش تعديل ولا حذف لأي سؤال. العمود إضافة بس، والتطبيق مش بيقراه دلوقتي.

alter table v2.questions
  add column if not exists quality_status text not null default 'legacy';

alter table v2.questions
  drop constraint if exists questions_quality_status_known;
alter table v2.questions
  add constraint questions_quality_status_known
  check (quality_status in ('verified','legacy','rejected')) not valid;

create index if not exists questions_quality_status_idx
  on v2.questions (quality_status);

-- التعبئة بتتم بالمعرّفات من ملف quality-status.csv على دفعات (PostgREST PATCH).
-- كل الصفوف بتبدأ legacy بالافتراضي، فالتعبئة بتلمس الـverified والـrejected بس.

-- للتأكد بعد التعبئة:
select quality_status, count(*) from v2.questions group by 1 order by 2 desc;

-- الرجوع الكامل (مفيش فقدان بيانات):
-- update v2.questions set quality_status = 'legacy';
-- أو: alter table v2.questions drop column quality_status;
