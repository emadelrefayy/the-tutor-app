# تقرير الأداء — نتائج التجربة على نسخة محلية

الملف: `supabase/migrations/20261221000600_student_report.sql` (قراية بس، مابيغيرش أي صف).
Postgres محلي (`examnight`)، مشروع إيماد ما اتلمسش.

| الحالة | النتيجة |
|---|---|
| طالب عنده ١١ محاولة كلها صح | `answered: 11`, `correct: 11`, `accuracy: 100`, `points: 660`, `days: 1`, `hints_paid: 1` |
| مادة واحدة | `subjects: [{subject_id: arabic, answered: 11, correct: 11, accuracy: 100}]` |
| بعد إجابة غلط واحدة | `answered: 12`, `correct: 11`, `accuracy: 92`، وظهر الدرس في `lessons`: `الدرس الأول (الاستماع): سر الحياة` بـ`wrong: 1` |
| توكن غلط | `unauthenticated` |

`hints_free` بيعدّ التلميح الأول (المجاني)، و`hints_paid` بيعدّ اللي دفع عليه (تلميحين أو أكتر) — ده اللي بند ٤٠ محتاجه.
