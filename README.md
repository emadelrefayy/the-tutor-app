# ذا تيوتور — The Tutor

لعبة مراجعة للطلبة، مبنية بـFlutter، وبتشتغل على بيانات Supabase في schema اسمه `v2`
جنب اللعبة القديمة من غير ما تلمسها.

A revision game for school students. Flutter app, Supabase backend, isolated `v2`
schema next to the old live game so nothing there is touched.

---

## بالعربي

### المشروع ده إيه
تطبيق موبايل بيسأل الطالب أسئلة من منهجه (صف + مادة + ترم)، بيحسب النقاط على
السيرفر مش على الموبايل، وبيفضل شغال من غير نت ويزامن لوحده لما النت يرجع.

وفيه **جدول مذاكرة** الطالب بيعمله بنفسه (مادة → يوم → وقت) في ٣ ضغطات، بيتحفظ
على جهازه وبيشتغل أوفلاين. التفاصيل في [`docs/study-plan.md`](docs/study-plan.md).

### إيه اللي محتاج يتسطّب على اللابتوب
1. **Flutter** (القناة المستقرة). اتأكد بالأمر:
   ```
   flutter --version
   flutter doctor
   ```
   لازم `flutter doctor` يوريك Android toolchain ✓. لو مش موجود، نزّل Android
   Studio مرة واحدة وافتحه، وهو بينزّل الـSDK.
2. **Java** اللي بيجي مع Android Studio (مش محتاج تنزّل حاجة لوحده).
3. **Git** عشان تسحب المشروع.

### إزاي تبني الـAPK خطوة بخطوة
من جوه فولدر المشروع:

```
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

الملف بيطلع في:
```
build/app/outputs/flutter-apk/app-release.apk
```

انقله للموبايل بالكابل أو واتساب (غيّر اسمه لـ`the-tutor.apk` عشان يبقى واضح)،
وافتحه على الموبايل واسمح بالتسطيب من مصدر غير معروف.

**أول مرة بس**: الموبايل لازم يبقى متصل بالنت عشان ينزّل بنك الأسئلة. بعد كده
التطبيق بيشتغل من غير نت، واللي بيعمله الطالب بيتخزن على الموبايل ويتزامن لوحده.

### إزاي تشغل الاختبارات
```
flutter test
```
١٥٤ اختبار. آخر مرة كلهم نجحوا و`flutter analyze` طلع «No issues found».

وفي اختبارات SQL على قاعدة البيانات في `supabase/tests/` — بتتشغّل في SQL editor.

### قبل أول تشغيل
اقرا [`docs/first_run_ar.md`](docs/first_run_ar.md): مفتاح المدرّس، وإضافة الطلبة،
ونقل الأرصدة القديمة. من غير الخطوات دي التطبيق بيفتح بس محدش يعرف يدخل.

### الدوكيومنتيشن
| الملف | فيه إيه |
|---|---|
| [`docs/architecture.md`](docs/architecture.md) | معمارية التطبيق: الطبقات، الحالة، المزامنة، الشغل أوفلاين |
| [`docs/database-v2.md`](docs/database-v2.md) | جداول `v2` ودوالها وقواعد الأمان، وملفات الـmigration |
| [`docs/content-pipeline.md`](docs/content-pipeline.md) | خط إنتاج المحتوى: الكتب ← الفهارس ← البنوك ← السيرفر ← التطبيق |
| [`docs/answers-and-folding.md`](docs/answers-and-folding.md) | قواعد التصحيح والطيّة (الإجابة المكتوبة إمتى تتحسب صح) |
| [`docs/adding-subject-or-grade.md`](docs/adding-subject-or-grade.md) | إزاي تضيف مادة أو صف جديد |
| [`docs/study-plan.md`](docs/study-plan.md) | جدول المذاكرة: الطالب بيعمله بنفسه، محفوظ على الجهاز، وشغال أوفلاين |
| [`docs/known-gaps.md`](docs/known-gaps.md) | الفجوات المعروفة والناقص |
| [`docs/first_run_ar.md`](docs/first_run_ar.md) | خطوات أول تشغيل بالترتيب |
| [`docs/data_gaps.md`](docs/data_gaps.md) | سجل كل قرار وكل فجوة في المحتوى بالتفصيل |

### هيكل المشروع
```
lib/
  core/        الإعدادات، الخط، النصوص، التخزين، المزامنة، عميل Supabase
  features/    كل شاشة/خاصية لوحدها: data + domain + presentation
supabase/
  migrations/  ١٩ ملف SQL بالترتيب
  tests/       اختبارات SQL
tool/          سكربتات بايثون: تحميل المحتوى، نقل الأرصدة، فحص الملفات
assets/
  content/     الباكدج المشحون مع التطبيق (نسخة صغيرة)
  characters/  رسم الشخصيات
  fonts/       خط Tajawal
docs/          الدوكيومنتيشن
test/          اختبارات Dart
```

### الأسرار
الريبو مفيهوش أي سر: لا `service_role` ولا connection string ولا PIN.
اللي موجود هو **المفتاح العام** (`sb_publishable_...`) وده مصمم يبقى في التطبيق،
وكل اللي يقدر يعمله هو تنفيذ الدوال المسموحة للطالب.

---

## In English

### What this is
A Flutter revision game for students. Questions come from the school curriculum
(grade + subject + term). Points are computed on the server, never on the phone.
The app works offline and syncs by itself when the network comes back.

It also has a **study timetable** the student builds in three taps (subject →
day → time). It is stored on the phone and works fully offline; see
[`docs/study-plan.md`](docs/study-plan.md).

### Requirements
- Flutter (stable channel) with a working Android toolchain (`flutter doctor`)
- Android Studio (brings the SDK and Java)
- Git

### Build the APK
```
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
Output: `build/app/outputs/flutter-apk/app-release.apk`

Install it on the phone (allow install from unknown sources). The first launch
needs a network connection to download the question bank; after that the app
works offline.

### Run the tests
```
flutter test
```
154 widget/unit tests, plus SQL checks under `supabase/tests/` that run in the
SQL editor.

### Before the first run
Read [`docs/first_run_ar.md`](docs/first_run_ar.md) (Arabic): teacher key, adding
students, migrating old balances.

### Architecture in one paragraph
`lib/core` holds configuration, theme, localisation, storage, the sync queue and
the Supabase client. Each feature under `lib/features` is split into `data`
(repositories and remote data sources), `domain` (plain models and rules) and
`presentation` (Riverpod controllers and widgets). The database lives in the
`v2` schema of an existing Supabase project: tables are closed to clients, and
every read or write goes through a `security definer` function that checks a
session token or the teacher key itself.

### Secrets
No secrets in this repository: no `service_role` key, no connection string, no
PIN. Only the publishable key ships with the app, and it can do nothing beyond
calling the student functions.

### الإعلان (بوست من الداشبورد)
المدرّس بيكتب جملة في الداشبورد ويضغط بوست، فتظهر في اللعبة في كارت على
الرئيسية فوق «جدول المذاكرة». السلسلة كاملة:

- **السيرفر:** جدول `v2.announcements` + الدوال `v2.announcement()` (قراءة،
  من غير توكن)، `v2.teacher_set_announcement(...)`, `v2.teacher_clear_announcement(...)`,
  `v2.teacher_announcements(...)` — كلها `SECURITY DEFINER`، والكتابة بمفتاح المدرّس.
- **الداشبورد:** `lib/features/announcements/` (شاشة + repository + domain).
- **اللعبة:** `lib/features/announcement/` — الكارت في `home_screen.dart`،
  والقراءة من `announcement()` مع نسخة محفوظة على الجهاز للعرض أوفلاين.

الحالة الحالية: مجرّبة لايف في ٢٢/١٢/٢٠٢٦ — كتابة ← ظهور في قراءة الطالب ←
مسح ← رجوع `null`.

### النسخة الحالية
`0.3.7+11` — التحميل من ريبو
[`the-tutor-downloads`](https://github.com/emadelrefayy/the-tutor-downloads/releases/latest).
