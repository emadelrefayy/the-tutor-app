# الإعلان — نتائج التجربة على نسخة محلية

الملف: `supabase/migrations/20261221000800_announcement.sql`. Postgres محلي، مشروع إيماد ما اتلمسش.

| الحالة | النتيجة |
|---|---|
| مفيش إعلان | `v2.announcement()` → `null` (مفيش صفوف) |
| إعلان واحد نشط | رجع `{"id":...,"title":"امتحان الترم","body":"راجع الوحدة الأولى","link":"https://example.com/x","published_at":...}` |
| لينك مش http/https (`javascript:alert(1)`) | **اترفض** بقاعدة `announcements_link_ok` — الصف ما اتسجلش |
| إعلان مش نشط | مش بيرجع (الشرط `is_active`) |
| الأحدث | الأحدث `published_at` هو اللي بيرجع |
