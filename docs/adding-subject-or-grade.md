# إزاي تضيف مادة أو صف جديد

الترتيب من الآخر للأول: التطبيق بيقرا من السيرفر، والسيرفر بياخد من البنك،
والبنك بيتعمل من الكتاب. فابدأ من الكتاب.

## ١) مادة جديدة في صف موجود
1. **الكتاب والفهرس**: حمّل كتاب الوزارة واعمل فهرسه (وحدات/دروس/صفحات) في
   `/downloads/termN_index/`.
2. **البنك**: حمّل بنك أسئلة الكتاب.
3. **التحميل**:
   ```bash
   python3 tool/load_term2_banks.py --grade 4 --write
   ```
   السكربت بيعرف المادة من اسم الملف (`SUBJECT_ALIAS`). لو مادة جديدة خالص،
   ضيفها في `SUBJECT_ALIAS` وفي جدول `v2.subjects`.
4. **المنهج في التطبيق**: ضيف اسم المادة في `lib/features/content/domain/curriculum.dart`
   تحت الصف المناسب. ده اللي بيخلي الشاشة تعرضها، ولو عدد أسئلتها صفر تظهر
   «قريبًا».
5. **الاختبار**: `flutter test` — فيه اختبار بيتأكد إن كل (صف، مادة) في المنهج
   ليه صف في `curriculum.dart` بس، مفيش حاجة تانية مطلوبة.

## ٢) صف جديد (مثلاً صف ٧)
1. البنوك والفهارس للصف كله.
2. `v2.students.grade` و`v2.questions.grade` بيدعموا ١..٦ (check constraint).
   لو الصف بره المدى، لازم migration بيوسّع الـcheck:
   ```sql
   alter table v2.students drop constraint students_grade_check;
   alter table v2.students add constraint students_grade_check check (grade between 1 and 7);
   ```
   ونفس الحاجة لـ`questions` و`balances` و`attempts`.
3. `curriculum.dart`: ضيف الصف ٧ وقايمة مواده.
4. `renumber_math_units.py` لو الرياضيات محتاجة ترقيم.
5. `build_seed_pack.py` عشان الباكدج المشحون يبقى فيه سؤال لكل صف.

## ٣) ترم جديد
الترم قيمة في `v2.questions.term` (١ أو ٢). لو بقى فيه ترم تالت:
1. وسّع الـcheck على `term`.
2. ضيف الترم في `curriculum.dart` (`terms`).
3. الحمّل البنوك بـ`--term 3`.

## ٤) شخصية جديدة
1. ضيف صف في `v2.characters`: `id`, `name`, `subject`, `personality`, `art`, `animations`.
2. اعمل فولدر `assets/characters/<id>/` وحط فيه ٥ صور بأسماء الحالات:
   `idle`, `happy`, `thinking`, `sad`, `celebrating` — PNG أو JPG.
3. ضيف الفولدر في `pubspec.yaml` تحت `assets:`.
4. الاختبار بيفرض إن اسم الفولدر = id الشخصية، فأي اختلاف يمسكه الاختبار.

## ٥) سؤال جديد
- عن طريق البنك (الطريقة العادية)، مش بإدخال يدوي.
- لو سؤال واحد بس: `insert` في `v2.questions` بنفس الأعمدة، وبعدها ارفع نسخة
  باكدج جديدة (`content_packs.version` + 1) عشان التطبيقات تنزّلها.

## ٦) بعد أي إضافة
```bash
flutter analyze
flutter test
```
وفي SQL editor:
```
\i supabase/tests/scoring_checks.sql
\i supabase/tests/written_checks.sql
```

## حاجات ما تعملهاش
- ما تحمّلش بنك قبل ما تراجع عيّنة منه.
- ما تدمجش سؤالين ليهم نفس النص بس لغتين مختلفتين — دي أسئلة مختلفة.
- ما تغيّرش صعوبة مادة كلها قيمة واحدة على أساس سؤال واحد.
- ما تشغّلش migration على مشروع فيه لعبة شغالة من غير ما تتأكد إنها في `v2` بس.
