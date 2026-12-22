-- رقم اللعبة بقى عدّاد عادي: ١٠، ١١، ١٢ … ٩٩، ١٠٠، ١٠١ — من غير أصفار على
-- الشمال ومن غير سقف. اللي بيتخزن هو نفسه اللي بيتعرض (نص من غير padding).
--
-- السبب: أطفال أولى ابتدائي مش بيحفظوا ٦ أرقام، واسم «رقم دخول» كان بيلبّس
-- عليهم إنه الباسورد. الاسم في «أنا» بقى «رقمك في اللعبة».
--
-- الترحيل ده بيعمل حاجتين:
--   ١) يعمل sequence للعدّاد (`v2.student_login_no_seq`) يبدأ من ١٠، ويخلّي
--      `v2.new_login_no` تاخد الرقم اللي بعده — فمفيش تصادم أصلًا، والـunique
--      index على `login_no_hash` بيفضل شبكة أمان.
--   ٢) يدّي كل الطلبة الموجودين أرقام من ١٠ وطالع بالترتيب (صف، رقم الطالب).
--
-- ⚠ لازم يتنفّذ مرة واحدة بس. الأرقام القديمة (٦ أرقام) بتتشال، فأي طالب كان
--   معاه رقم قديم بيبقى رقمه الجديد هو اللي يدخل بيه. الباسورد مش بيتغيّر
--   (مربوط بالطالب نفسه مش بالرقم).

-- ------------------------------------------------------------- العدّاد ----
create sequence if not exists v2.student_login_no_seq start with 10;

-- المولّد: الرقم اللي بعده في العدّاد، نص من غير أصفار.
create or replace function v2.new_login_no()
returns text
language plpgsql
security definer
set search_path = v2, extensions
as $$
begin
  return nextval('v2.student_login_no_seq')::text;
end;
$$;

revoke all on function v2.new_login_no() from public;

-- ------------------------------------------------ إعادة توليد الموجودين ----
do $$
declare
  r    record;
  v_no text;
begin
  perform set_config('search_path', 'v2, extensions, public', false);

  -- بنفضّي الهاش الأول عشان الـunique index ما يشتكيش وإحنا بنبدّل الأرقام.
  -- pin_enc بيتكتب من جديد مع كل رقم، فمفيش رقم قديم بيفضل مخزّن.
  update v2.students set login_no_hash = null where login_no_hash is not null;

  for r in
    select s.id from v2.students s order by s.grade, s.student_no, s.id
  loop
    v_no := v2.new_login_no();

    update v2.students
       set login_no_hash = v2.token_hash(v_no)
     where id = r.id;

    insert into v2.student_secrets (student_id, pin_enc)
    values (r.id, pgp_sym_encrypt(v_no, v2.pin_key()))
    on conflict (student_id) do update
      set pin_enc    = excluded.pin_enc,
          updated_at = now();
  end loop;
end;
$$;
