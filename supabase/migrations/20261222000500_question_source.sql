-- مصدر كل سؤال: الكتاب والصفحة المطبوعة.
--
-- ليه؟ عشان نقدر نختار أسئلة درس معين ونتحقق من الإجابة من الكتاب،
-- ولإن مراجعة الأرقام محتاجة تعرف كل سؤال جاي من أي صفحة.
--
-- الملف ده آمن يتنفّذ أكتر من مرة: كل خطوة فيها if not exists.
-- مفيش أي تعديل على نص سؤال ولا على اختياراته، ومفيش حذف.

-- ١) التلات أعمدة
alter table v2.questions add column if not exists source_kind text;
alter table v2.questions add column if not exists source_book text;
alter table v2.questions add column if not exists source_page integer;

comment on column v2.questions.source_kind is
  'نوع المصدر: book_exercise / book_text / assessment / authored / live_game / science / student_book / legacy_unknown.';

comment on column v2.questions.source_book is
  'اسم ملف كتاب الوزارة اللي السؤال جاي منه (زي Math_Ar_prim4_TR1.pdf). null = مش معروف.';
comment on column v2.questions.source_page is
  'رقم الصفحة المطبوعة في الكتاب (مش رقم صفحة الـPDF). null = مش معروف، مش صفر.';

-- ٢) نوع المصدر من القيم المعروفة بس (بس مش بنرفض صفوف قديمة).
alter table v2.questions drop constraint if exists questions_source_kind_known;
alter table v2.questions
  add constraint questions_source_kind_known
  check (source_kind is null or source_kind in (
    'book_exercise', 'book_text', 'assessment', 'authored',
    'live_game', 'science', 'student_book', 'legacy_unknown')) not valid;

-- ٣) الصفحة إما معروفة ورقم موجب، أو null. ممنوع صفر.
alter table v2.questions drop constraint if exists questions_source_page_positive;
alter table v2.questions
  add constraint questions_source_page_positive
  check (source_page is null or source_page > 0) not valid;

-- ٤) فهرس عشان اختيار «أسئلة صفحة/كتاب معين» يبقى سريع.
create index if not exists questions_source_book_page_idx
  on v2.questions (source_book, source_page);

-- ٥) دالة تعبئة: بتاخد دفعة صفوف JSON وبتحدّث الكتاب والصفحة بس.
--
-- الشكل: [{"id":"G1T1-AR-001","kind":"book_exercise","book":"Arabic_prim1_T1.pdf","page":7}, ...]
-- بترجّع عدد الصفوف اللي اتغيّرت، عشان نقارن قبل/بعد.
create or replace function v2.set_question_source(p_rows jsonb)
returns integer
language plpgsql
security definer
set search_path = v2
as $$
declare
  v_count integer;
begin
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' then
    raise exception 'p_rows لازم يكون array';
  end if;

  with incoming as (
    select (r->>'id')                        as id,
           nullif(btrim(r->>'kind'), '')     as kind,
           nullif(btrim(r->>'book'), '')     as book,
           nullif(btrim(r->>'page'), '')::int as page
    from jsonb_array_elements(p_rows) r
  )
  update v2.questions q
     set source_kind = i.kind,
         source_book = i.book,
         source_page = i.page
    from incoming i
   where q.id = i.id
     and (q.source_kind is distinct from i.kind
          or q.source_book is distinct from i.book
          or q.source_page is distinct from i.page);

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- الدالة دي للأدمن بس: الطلبة مش بيكتبوا في بنك الأسئلة.
-- مهم: بعد السحب لازم ندي الصلاحية لـservice_role، وإلا التعبئة بترجع 403.
revoke all on function v2.set_question_source(jsonb) from public;
revoke all on function v2.set_question_source(jsonb) from anon;
revoke all on function v2.set_question_source(jsonb) from authenticated;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function v2.set_question_source(jsonb) to service_role;
  end if;
end $$;
