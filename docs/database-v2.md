# قاعدة البيانات — schema v2

كل حاجة في schema اسمه `v2` جوه مشروع Supabase الموجود. مفيش أي جدول أو دالة في
`public` بتخص التطبيق ده، واللعبة القديمة في schema اسمه `game` ومالهاش أي لمس.

## الجداول

| الجدول | فيه إيه | ملاحظات |
|---|---|---|
| `v2.students` | الطالب: `id`, `display_name`, `grade`, `student_no`, `is_test`, `created_at`, `retired_at` | `student_no` رقم متسلسل في الصف. مفيش delete: الطالب بيتقاعد |
| `v2.student_secrets` | `pin_hash` (bcrypt), محاولات فاشلة, `locked_until` | ما بيترجعش لأي عميل |
| `v2.login_sessions` | توكن الجلسة **مشفّر** (hash) + تاريخ الانتهاء | التوكن نفسه ما بيتخزنش |
| `v2.login_events` | سجل محاولات الدخول (نجحت / فشلت) | للمراجعة |
| `v2.balances` | `student_id`, `grade`, `balance`, `client_updated_at`, `revision`, `updated_at` | مفتاح أساسي (طالب، صف). القاعدة: الأحدث يكسب |
| `v2.presence` | آخر ظهور للطالب | «متصل» = اتشاف في آخر ٩٠ ثانية |
| `v2.questions` | بنك الأسئلة: صف، مادة، ترم، وحدة، درس، نوع، اختيارات، إجابة | نوعين: `choice` و`written` |
| `v2.subjects` | المواد وأسماؤها بالعربي والإنجليزي | |
| `v2.content_packs` | نسخة الباكدج ومتى اتنشرت ومين النشط | نسخة واحدة نشطة بس |
| `v2.characters` | الشخصيات: id، اسم، مادة، شخصية، مسارات الرسم والأنيميشن | الرسم ملفات في التطبيق |
| `v2.attempts` | كل محاولة إجابة: السؤال، الاختيار، صح/غلط، الوقت، التلميحات، النقاط | النقاط بتتحسب هنا |
| `v2.attendance` | حضور الطالب يوم بيوم | |
| `v2.honour_entries` | لوحة التكريم: مين اخد كارت، صور مرفوعة، موافقة | |
| `v2.honour_photo_events` | سجل خطوات صورة التكريم (رفع/موافقة/رفض) | |
| `v2.teacher_keys` | مفتاح المدرّس (hash) | صف واحد بس، بيتحط مرة واحدة |
| `v2.game_settings` | إعدادات على السيرفر (أرقام ونصوص) | عشان التغيير ما يحتاجش build |

## الدوال (كل حاجة بتعدي من هنا)

### للطالب — بتتنادى بالمفتاح العام
| الدالة | بتعمل إيه |
|---|---|
| `student_login(name, number, pin, grade)` | بتدخل الطالب وترجع توكن |
| `student_logout(token)` | بتلغي الجلسة |
| `student_balance(token)` | أرصدة الطالب لكل صف |
| `student_sync_balance(token, grade, balance, client_updated_at, revision)` | بتكتب رصيد بقاعدة الأحدث-يكسب |
| `submit_attempt(token, question_id, chosen_index, hint_used, client_answered_at)` | إجابة اختيار من متعدد — النقاط على السيرفر |
| `submit_written_attempt(token, question_id, answer, hint_used, client_answered_at)` | إجابة مكتوبة — التصحيح على السيرفر |
| `record_answer(...)` | نفس الحاجة مع دعم التلميحات |
| `student_week(token)` / `student_cups(token)` / `student_honour(token)` | لوحة الطالب |
| `student_heartbeat(token)` | تحديث «متصل» |
| `leaderboard(token, grade)` | ترتيب الصف + الترتيب العام |
| `online_students(token)` | مين متصل |
| `content_pack(token, schema_version)` | الباكدج الكامل |
| `pack_version()` | رقم النسخة النشطة (من غير توكن) |
| `student_submit_honour_photo` / `student_withdraw_honour_photo` | صور التكريم |

### للمدرّس — بتتنادى بمفتاح المدرّس
| الدالة | بتعمل إيه |
|---|---|
| `set_teacher_key(key)` | مرة واحدة، وبعدها بترفض تشتغل تاني |
| `teacher_roster(key)` | كل الطلبة |
| `teacher_add_student(key, name, grade)` | طالب جديد + رقم متسلسل + صف رصيد صفر |
| `teacher_reset_pin(key, student_id)` | تصفير الرقم السري |
| `teacher_retire_student(key, student_id)` | تقاعد (مش حذف) |
| `teacher_week_board(key)` / `teacher_honour_entries(key)` | لوحات المدرّس |
| `teacher_grant_honour` / `teacher_honour_candidates` / `teacher_record_consent` / `teacher_review_honour_photo` | التكريم وصوره |
| `teacher_settings(key)` / `teacher_set_setting(key, ...)` | الإعدادات |
| `teacher_roster(key)` | كل الطلبة **مع الرصيد** في نفس الرد (من غير نداء تاني) |
| `teacher_update_student(key, student_id, name, grade)` | تعديل اسم/صف؛ لو الصف اتغيّر الرصيد بينتقل معاه لصفه الجديد |
| `teacher_set_balance(key, student_id, grade, balance)` | تحديد الرصيد بقيمة مطلقة (مش فرق)، مع رفع `revision` |
| `teacher_set_announcement(key, text)` / `teacher_clear_announcement(key)` | إعلان للمدرّس/المدرسة يظهر لكل الطلبة |
| `teacher_announcements(key)` | الإعلانات الحالية + سجلها |
| `teacher_add_login_no(key, ...)` | إضافة رقم دخول يدويًا (لو التسلسل التلقائي مش مطلوب) |

### داخلية (مش متاحة للعميل)
`assert_teacher`, `auth_student`, `norm_name`, `norm_number`, `token_hash`,
`fold_written`, `fold_written_word`, `normalise_written`, `expand_written`,
`written_answer_matches`, `game_day`, `game_week_start`, `weekly_board`,
`setting_int`, `setting_text`, `setting_json`.

## قواعد الأمان
1. **Row Level Security شغالة على كل جدول** ومفيش policy بتسمح للعميل يقرا
   الجدول مباشرة. كل حاجة عبر دوال `security definer` بتتحقق بنفسها من التوكن
   أو من مفتاح المدرّس.
2. `anon` و`authenticated` ليهم `usage` على الـschema بس، و`execute` على دوال
   الطالب بس.
3. `service_role` (اللي بيتستخدم من السيرفر ومن سكربتات التحميل) ليه قراءة
   وكتابة على المحتوى والأرصدة — **ومفتاحه مش موجود في الريبو ده ولا في التطبيق**.
4. PINs بـbcrypt، والتوكنات بتتخزن hash.
5. مفيش حذف طالب: `on delete restrict` على كل الجداول اللي بتشاور على `students`،
   فالـdelete بيفشل بدل ما يمسح تاريخ الطالب.

## ملفات الـmigration
١٩ ملف في `supabase/migrations/`، بيتنفذوا بالترتيب:

```
20261218000100_schema.sql                 الجداول والفهارس وRLS
20261218000200_student_functions.sql      دوال الطالب
20261218000300_teacher_functions.sql      دوال المدرّس
20261218000400_seed_content.sql           محتوى تجريبي + الشخصيات
20261219000100_scoring.sql                النقاط
20261219000200_weekly_ladder.sql          لوحة الأسبوع
20261219000300_honour_board.sql           التكريم
20261219000400_open_decisions.sql         إعدادات وقرارات
20261219000500_ranking_from_attempts.sql  الترتيب من المحاولات
20261219000600_content_pack_3.sql         باكدج ٣
20261219000700_teacher_screens.sql        شاشات المدرّس
20261219000800_content_pack_4_both_terms.sql
20261219000900_written_answers.sql        الإجابات المكتوبة
20261219001000_written_fold.sql           الطيّة
20261219001100_pending_ddl.sql            DDL معلّق
20261219001101_content_pack_4_data.sql    بيانات الباكدج
20261219001200_fold_letter_forms.sql      أشكال الحروف
20261219001300_fold_order.sql             ترتيب الطيّة
20261219001400_fold_plain_literals.sql    الطيّة بحروف عادية
20261222000700_accepted_indices.sql       قبول أكتر من إجابة مكتوبة
20261222000800_login_accounts.sql         حساب دخول لكل طالب
20261222000900_teacher_add_login_no.sql   إضافة رقم دخول يدويًا
20261222001000_login_no_counter.sql       رقم الدخول بقى عدّاد (١٠، ١١، ١٢ …)
20261222001100_teacher_announcement.sql   دوال الإعلان (set/clear/list)
20261222001200_teacher_student_admin.sql  أدمن الطالب: الرصيد مع نقل الصف
```

**مهم**: الملفات دي بتتلصق في SQL editor. الـeditor بينفّذ الجملة لوحدها، فأي
ملف SQL جديد لازم كل جملة فيه تشتغل مستقلة (مفيش `on commit drop` ولا temp tables
مشتركة). فيه أداة بتتأكد من ده: `tool/run_sql_like_editor.py`.

## اختبارات SQL
`supabase/tests/`:
- `scoring_checks.sql` — النقاط والتلميحات.
- `written_checks.sql` — تصحيح الإجابات المكتوبة والطيّة.
- `written_bank_report.sql` — تقرير عن بنك الأسئلة المكتوبة.
