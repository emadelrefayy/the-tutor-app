-- نوع سؤال جديد: صح/خطأ.
--
-- الصح/الخطأ بيتخزن زي الاختيار: بديلين في options (صح، خطأ) وcorrect_index
-- بيقول الصح. مفيش نص بيتقارن، فإجابة صح مستحيل تتحسب غلط.
--
-- القيد القديم كان بيسمح بـchoice وwritten بس، فإضافة القيمة الجديدة لازم
-- تتعدل هنا، وإلا اللزق بيرفض.

alter table v2.questions drop constraint if exists questions_kind_check;
alter table v2.questions add constraint questions_kind_check
  check (kind in ('choice', 'written', 'true_false'));

-- سؤال صح/خطأ لازم يكون له بديلين بالظبط، وفيه إجابة واحدة محددة.
alter table v2.questions drop constraint if exists questions_true_false_shape;
alter table v2.questions add constraint questions_true_false_shape
  check (
    kind <> 'true_false'
    or (jsonb_array_length(options) = 2 and correct_index in (0, 1))
  );
