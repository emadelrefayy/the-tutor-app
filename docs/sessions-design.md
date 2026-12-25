# سيشن جماعية (Quiz Session) — تصميم

> القرارات اللي جاية من إيماد: **متزامن**، بتايمر، صاحب السيشن يدوس «ابدأ» فيبدأ عند الكل في نفس اللحظة،
> الأسئلة تتخزن بالـids وقت الإنشاء (مش وقت اللعب)، الترتيب حسب النتيجة والتعادل بيتحل بالأسرع.

## ١. الشكل اللي اللاعب يشوفه

1. صاحب السيشن: يختار الصف (بيتحدد من حسابه) + المادة (أو كل المواد) + عدد الأسئلة (١٠/١٥/٢٠/٣٠/٤٠/٥٠).
2. السيرفر يعمل السيشن ويرجّع **كود ٦ حروف**.
3. الصحاب يدخلوا الكود → يظهروا في «غرفة الانتظار» (lobby) بأسمائهم.
4. صاحب السيشن يدوس «ابدأ» → السيرفر يخزّن `started_at` ويبعت للكل نفس اللحظة.
5. كل لاعب يمشي في الأسئلة بنفس الترتيب، والتايمر واحد للكل (باقي الوقت من `started_at`).
6. لما الوقت يخلص (أو الكل يخلّص): تصحيح تلقائي + ترتيب.

## ٢. الجداول في `v2`

```sql
-- السيشن نفسها
create table v2.quiz_sessions (
  id            uuid primary key default gen_random_uuid(),
  code          text not null unique,              -- ٦ حروف، uppercase
  host_student  uuid not null references v2.students(id),
  grade         int  not null,
  subject_key   text,                              -- null = كل المواد
  question_count int not null check (question_count between 10 and 50),
  duration_seconds int not null,                   -- محسوبة من question_count (تحت)
  status        text not null default 'lobby',     -- lobby | running | finished | canceled
  created_at    timestamptz not null default now(),
  started_at    timestamptz,                       -- لحظة البدء (مرجع التايمر للكل)
  ends_at       timestamptz,                       -- started_at + duration
  finished_at   timestamptz
);

-- مين اشترك
create table v2.session_players (
  session_id   uuid not null references v2.quiz_sessions(id) on delete cascade,
  student_id   uuid not null references v2.students(id),
  nickname     text not null,
  joined_at    timestamptz not null default now(),
  score        int not null default 0,
  correct_count int not null default 0,
  answered_count int not null default 0,
  last_answer_at timestamptz,                      -- لحل التعادل بالأسرع
  finished_at  timestamptz,
  primary key (session_id, student_id)
);

-- الأسئلة المثبّتة وقت الإنشاء: نفس المجموعة ونفس الترتيب للكل
create table v2.session_questions (
  session_id  uuid not null references v2.quiz_sessions(id) on delete cascade,
  position    int  not null,                       -- ١..question_count
  question_id text not null,                       -- v2.questions.id
  primary key (session_id, position),
  unique (session_id, question_id)
);

-- الإجابات
create table v2.session_answers (
  session_id   uuid not null,
  student_id   uuid not null,
  position     int  not null,
  chosen_index int,
  is_correct   boolean not null,
  answered_at  timestamptz not null default now(),
  primary key (session_id, student_id, position),
  foreign key (session_id, student_id) references v2.session_players(session_id, student_id) on delete cascade,
  foreign key (session_id, position) references v2.session_questions(session_id, position) on delete cascade
);
```

كل الجداول دي **في `v2` بس**، ومفيش أي وصول مباشر من التطبيق: كل حاجة عبر دوال RPC
(زي باقي المشروع: `content_pack`, `pack_version`).

## ٣. الدوال (RPC)

| الدالة | اللي بتعمله |
|---|---|
| `session_create(p_token, p_subject, p_count)` | تتحقق من التوكن، تختار الأسئلة، تحسب `duration_seconds`، ترجّع `{code, session_id, question_count, duration_seconds}` |
| `session_join(p_token, p_code)` | تضيف اللاعب في `lobby`؛ لو السيشن بدأت ترجّع `already_started` |
| `session_lobby(p_session)` | أسماء اللاعبين وحالتهم (للتحديث في غرفة الانتظار) |
| `session_start(p_session)` | صاحب السيشن بس: `status='running'`, `started_at=now()`, `ends_at=now()+duration` |
| `session_state(p_session)` | للاعب: الحالة + `ends_at` + الأسئلة (من غير إجابات) + نتيجته |
| `session_answer(p_session, p_position, p_chosen)` | تسجّل إجابة واحدة (idempotent: أول إجابة بس هي اللي تتحسب)، ترجّع صح/غلط |
| `session_finish(p_session)` | تصحيح نهائي + ترتيب؛ بتتنادى من صاحب السيشن أو تلقائيًا لما الوقت يخلص |
| `session_result(p_session)` | الترتيب النهائي (اسم، نتيجة، عدد صح، وقت آخر إجابة) |

**التايمر من السيرفر**: التطبيق بيحسب الباقي من `ends_at` (ساعة السيرفر)، مش من عنده.
عشان كده كل اللاعبين بيقفلوا في نفس اللحظة مهما كانت ساعات أجهزتهم غلط.

## ٤. الكود

- **٦ حروف** من أبجدية ٢٤ حرفًا: `A B C D E F G H J K L M N P Q R S T U V W X Y Z`
  (شيلنا `I` و`O` و`0` و`1` لأنهم بيتلخبطوا في السمع والكتابة).
- ٢٤⁶ ≈ **١٩١ مليون** احتمال → مش قابل للتخمين، ومحدش يقدر يعدّي على سيشن حد تاني.
- الكود بيُخزَّن uppercase، والمقارنة بتتطبيع (المستخدم لو كتب صغير أو حط مسافة، بنظبّطها).
- كل الكودات اللي بتتولد بتتفادى الحروف المتشابهة صوتيًا في العربي كمان: شيلنا `B/P` من الأول
  (B موجودة، P موجودة؟ لأ — شيلنا P) و`T/D` مش مشكلة في الكتابة فالسيشن.
- الاحتمال إن كود يتكرر: ١٩١ مليون، والتكرار بيتشاف بـ `unique` والسيرفر بيعيد التوليد.

## ٥. مدة السيشن (من عدد الأسئلة، ~١٥ ثانية للسؤال)

| عدد الأسئلة | المدة |
|---|---|
| ١٠ | ٣ دقايق (١٨٠ ث) |
| ١٥ | ٤ دقايق (٢٤٠ ث) |
| ٢٠ | ٥ دقايق (٣٠٠ ث) |
| ٣٠ | ٨ دقايق (٤٨٠ ث) |
| ٤٠ | ١٠ دقايق (٦٠٠ ث) |
| ٥٠ | ١٢ دقيقة (٧٢٠ ث) |

## ٦. اختيار الأسئلة (وقت الإنشاء، مش وقت اللعب)

1. المصدر: **الباكدج النشط بس** (`content_pack` للصف المطلوب) — يعني الأسئلة المصححة الجديدة دايمًا هي اللي بتلعب.
2. الفلترة: نفس الصف، ونفس المادة لو اتحددت، ومش سؤال «مكتوب» للصف الأول (زي قاعدة اللعب الحالية).
3. **التوزيع على الدروس**: بنجمّع الأسئلة حسب الدرس، وبنلف على الدروس بالدور (round-robin) لحد ما العدد يكمل،
   فمستحيل تطلع ١٠ أسئلة كلها من درس واحد.
4. جوه كل درس: ترتيب عشوائي، وبنخلط أنواع الأسئلة (اختيار/صح-خطأ/أكمل) بنسبة وجودها.
5. بنحاول نبعد عن أسئلة آخر ٣ سيشنز لنفس الصف (لو فيه بديل)، عشان مفيش تكرار ممل.
6. الترتيب النهائي بيتخلط مرة واحدة، وبيتخزن في `session_questions.position` — وده اللي كل اللاعبين بيلعبوه.

## ٧. قرارات قررتها أنا (تراجعها)

| السؤال | قراري | السبب |
|---|---|---|
| أقصى عدد لاعبين | **٣٠** | ٣٠ × ٥٠ سؤال = ١٥٠٠ إجابة في ١٢ دقيقة، ده آمن على الدوال الحالية. أكتر من كده محتاج مراقبة أداء. |
| دخول بعد البدء | **ممنوع** | لأن الأسئلة والتايمر واحد للكل؛ اللي يدخل متأخر بيبقى ظالم أو مظلوم. يقدر يدخل الغرفة بس كمتفرج. |
| لاعب خرج في النص | **يفضل محسوب باللي جاوبه**، والنتيجة بتتحسب على اللي سجّله | مش بنحذفه عشان الترتيب ما يتلخبطش، ومش بنوقّف السيشن لباقي اللاعبين. |
| الكل خلّص قبل الوقت | السيشن **بتخلص بدري** وأول ما آخر لاعب يخلّص | مفيش فايدة من استنى تايمر فاضي. |
| صاحب السيشن خرج | السيشن **بتكمل**، والإنهاء التلقائي بيحصل لما الوقت يخلص | مفيش لاعب يضيع لعبته عشان صاحبه قفل التطبيق. |
| إجابة بعد الوقت | **مش بتتحسب** (السيرفر بيرفض أي إجابة بعد `ends_at`) | التايمر واحد وحقيقي. |
| تعديل الإجابة | **ممنوع** (أول إجابة هي اللي تتحسب) | زي اللعب الفردي بالظبط. |
| التعادل | النتيجة الأعلى، وبعدها **أقل زمن لآخر إجابة**، وبعدها الأسبق في الدخول | الأسرع بيكسب زي ما إيماد طلب. |

## ٨. قرارات صاحب المشروع (٢٢ ديسمبر ٢٠٢٦)

- **إحصائيات السيشن منفصلة** عن اللعب الفردي (مش داخلة لوحة الشرف ولا تقرير المدرّس العادي).
- **نقاط السيشن ليها رصيد لوحدها** في `v2.session_points`، ومش بتتضاف لنقاط الفردي.
- **فيه ريماتش**: السيشن الجديدة بتشاور على الأصلية بـ `source_session` وبتاخد نفس الـids بنفس الترتيب.
- **الأيقونة**: من شخصية سليم المعتمدة في الـassets (قصّ الوش لو مفيش نسخة مربعة).

## ٩. التحقق

كل الدوال دي اتحمّلت واتجربت على **Postgres محلي** (مش على Supabase لسه):
- إنشاء سيشن: كود `WGFBQQ`، ١٠ أسئلة، ١٨٠ ثانية.
- انضمام لاعبين، غرفة الانتظار بتعرض الأسماء.
- البدء: `started_at` و`ends_at` مضبوطين من السيرفر.
- إجابة صح → `correct: true`، ومحاولة تانية على نفس السؤال → `already_answered`.
- محاولة دخول بعد البدء → `already_started`.
- الإنهاء: ترتيب صح (مريم أول بـ١٠ نقاط، سليم تاني بـ٠).
- رصيد السيشن: ١٠ نقاط + ١ فوز، في جدول منفصل عن نقاط الفردي.
- ريماتش: ١٠ أسئلة، و**نفس الـ١٠ ids** بتاعة السيشن الأصلية.

اللي لسه: شاشات السيشن في التطبيق، والتطبيق الفعلي للـDDL على مشروع Supabase.

## ١٠. التعديل المتزامن (٢٥ ديسمبر ٢٠٢٦) — قرار إيماد

إيماد قال بالحرف: **متزامن. كل الطلبة على نفس السؤال في نفس اللحظة، والتنافس على مين يجاوب الأول.**
قبل كده كان التايمر واحد للسيشن كلها وكل لاعب يمشي في الأسئلة بسرعته — ده مش تنافس، لأن
طالب في السؤال ٧ وطالب في السؤال ٢.

### اللي اتغيّر

| قبل | بعد |
|---|---|
| «ابدأ» يبدأ على طول | «ابدأ» يشغّل **عدّاد ٣ ثواني** عند الكل، وبعده السؤال الأول |
| كل لاعب بسرعته جوه تايمر واحد | **نافذة لكل سؤال**: الكل على نفس السؤال في نفس اللحظة |
| أي سؤال في أي وقت | الإجابة للسؤال الحالي بس (`not_current` لو حاول يسبق) |
| ١٠ نقاط ثابتة للصح | **١٠ + لحد ٥ على السرعة** |

### الحسبة (كلها على السيرفر)

- `starts_at` = لحظة ظهور السؤال الأول = وقت الدوس + ٣ ثواني.
- `per_question_seconds` = مدة السيشن ÷ عدد الأسئلة (١٠ أسئلة → ١٨ ثانية للسؤال).
- رقم السؤال الحالي = `floor((now() − starts_at) / per_question) + 1` — دالة `v2.session_position`،
  والنتيجة ٠ وقت العدّاد.
- الباقي من السؤال = نهاية نافذته − `now()`.
- السرعة: `bonus = ceil(5 × الباقي ÷ مدة السؤال)` بحد أقصى ٥، والغلط صفر.

### الإنهاء

- لما الوقت يخلص، أو **كل اللاعبين يجاوبوا كل الأسئلة** — أيهم أسبق. `v2.session_auto_finish`
  بتتنادى من `session_state`، والـ`update` مشروط بالحالة فمفيش نقاط بتتضاف مرتين.

### التطبيق

- `SessionState` بقى فيه `currentPosition` و`secondsLeftInQuestion` و`perQuestionSeconds`
  و`countdownSeconds` و`questionCount`، و`currentQuestion` بيرجّع سؤال اللحظة.
- الشاشة بتعرض **السؤال الحالي بس**، والعدّاد ٣-٢-١، وبعد الإجابة «جاوبت — السؤال الجاي في كذا ثانية».
- الـpoll شبكة أمان كل ٥ ثواني، ومؤقت دقيق بيضرب في آخر نافذة السؤال بالظبط
  (`_scheduleWindow`)، والعدّاد اللي قدام الطالب بينقص محليًا من `syncedAt`.

### التحقق (تشغيل حقيقي على Postgres محلي، مش كلام)

`tool/session_fixture.py` بيشغّل السيشن فعلًا بنوافذ حقيقية (١٨ ثانية) وبيسجّل الردود في
`test/fixtures/session_payloads.json`:

- عدّاد ٣ ثواني: `current_position = 0` و`countdown_seconds = 3`، والإجابة قبل العدّاد → `not_started`.
- بعد العدّاد: `current_position = 1`، والإجابة الصح → **١٥ نقطة** (١٠ + ٥ سرعة).
- نفس السؤال مرتين → `already_answered`، وسؤال مش الحالي → `not_current`.
- بعد نافذة السؤال: `current_position = 2` لوحده.
- إنهاء بالوقت (`ends_at` عدّى) → `finished`، وإنهاء بدري لما الكل يجاوب → `finished`.

### التنفيذ على السيرفر الحقيقي (٢٥ ديسمبر ٢٠٢٦)

الملف `supabase/migrations/20261225000100_session_lockstep.sql` **اتنفّذ على مشروع Supabase**
(عماد لزقه في SQL editor)، واتأكد بتشغيل حقيقي على السيرفر — مش من الكود:

`tool/session_live_check.py` بيعمل طالبين تجريبيين (`is_test`، أرقام ٩٩٩١/٩٩٩٢) وسيشن ويلعبها:

| الخطوة | رد السيرفر الحقيقي |
|---|---|
| `session_start` | `countdown_seconds: 3` · `per_question_seconds: 18` |
| قبل العدّاد | `current_position: 0` · الإجابة → `not_started` |
| بعد العدّاد | `current_position: 1` · الباقي ١٧ ثانية |
| إجابة سؤال ٥ وإحنا في ١ | `not_current` + `current_position: 1` |
| إجابة صح | `points: 15` (`speed_bonus: 5`) |
| نفس السؤال تاني | `already_answered` |
| بعد نافذة السؤال | `current_position: 2` لوحده · `my_score: 15` |
| إجابة السؤال ٢ | `points: 14` (`speed_bonus: 4`) |

**حاجات اتعلمناها من التشغيل الحقيقي:**
- `v2.token_hash` على السيرفر = **sha256** (النسخة المحلية القديمة كانت md5). أي سكربت اختبار
  لازم يستخدم sha256 وإلا هياخد `unauthenticated`.
- `service_role` عنده SELECT/INSERT على جداول `v2`، لكن **مفيش DELETE ولا UPDATE** على جداول
  السيشن (وUPDATE على `students` موجود). يعني صفوف السيشن التجريبي مش بتتمسح من الـAPI — بتتقفل
  بالـ`session_finish`، والطالب التجريبي بيتقاعد (`retired_at`).
