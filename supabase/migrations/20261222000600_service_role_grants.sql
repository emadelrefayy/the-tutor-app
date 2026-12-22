-- صلاحيات service_role على سكيما v2.
-- service_role هي المفتاح اللي بيستخدمه الأدمن/الأجنت من بره (مش التطبيق).
-- التطبيق بيدخل على الدوال بس، والدوال security definer.
grant execute on function v2.set_question_source(jsonb) to service_role;
grant select on all tables in schema v2 to service_role;
