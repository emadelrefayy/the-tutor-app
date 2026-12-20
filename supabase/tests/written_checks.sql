-- Checks for written (fill in the blank) questions.
--
-- Run after scoring_checks.sql on the same database:
--   psql -h /tmp -p 55432 -U postgres -d game_test -v ON_ERROR_STOP=1 \
--        -f supabase/tests/written_checks.sql
--
-- Every check either prints `ok: ...` or stops with `CHECK FAILED: ...`.

\set ON_ERROR_STOP on

create or replace function pg_temp.ok(p_cond boolean, p_label text)
returns void
language plpgsql
as $$
begin
  if p_cond is not true then
    raise exception 'CHECK FAILED: %', p_label;
  end if;
  raise notice 'ok: %', p_label;
end;
$$;

create or replace function pg_temp.ok_raises(p_sql text, p_message text, p_label text)
returns void
language plpgsql
as $$
declare
  v_raised text;
begin
  begin
    execute p_sql;
  exception when others then
    v_raised := sqlerrm;
  end;

  if v_raised is distinct from p_message then
    raise exception 'CHECK FAILED: % (expected "%", got "%")', p_label, p_message, coalesce(v_raised, 'no error');
  end if;

  raise notice 'ok: %', p_label;
end;
$$;

do $$
declare
  v_pack uuid := (select id from v2.content_packs where is_active limit 1);
  v_tok  text;
  v_right text;
  v_wrong text;
  v_choice text;
  v_count integer;
  v_added jsonb;
  v_res   jsonb;
begin
  perform pg_temp.ok(v_pack is not null, 'a pack is live before written answers are checked');

  select count(*) into v_count from v2.questions
   where pack_id = v_pack and kind = 'written' and grade = 1;
  perform pg_temp.ok(v_count > 0,
    'the live pack carries written questions for grade one');

  -- A student of grade one, through the same doors a phone uses. The teacher
  -- key was set by scoring_checks.sql, which runs before this file.
  v_added := v2.teacher_add_student('teacher-key-1', 'كاتب تجربة', 1);
  v_tok := v2.student_login('كاتب تجربة', v_added->>'student_no', '1111', 1)
             ->> 'token';
  perform pg_temp.ok(v_tok is not null, 'a grade-one student signs in');

  -- The first written question, answered the way a child types it: the
  -- accepted answer with extra spaces and without the diacritics.
  select q.id into v_right from v2.questions q
   where q.pack_id = v_pack and q.kind = 'written' and q.grade = 1
   order by q.id limit 1;

  select q.id into v_wrong from v2.questions q
   where q.pack_id = v_pack and q.kind = 'written' and q.grade = 1
   order by q.id offset 1 limit 1;

  select q.id into v_choice from v2.questions q
   where q.pack_id = v_pack and q.kind = 'choice' and q.grade = 1
   order by q.id limit 1;

  perform pg_temp.ok(v2.written_answer_matches(
      (select accepted_answers from v2.questions where id = v_right),
      (select accepted_answers->>0 from v2.questions where id = v_right) || '   '),
    'an answer with extra spaces still matches');

  perform pg_temp.ok(not v2.written_answer_matches(
      (select accepted_answers from v2.questions where id = v_right),
      'هذا ليس الجواب'),
    'a wrong answer does not match');

  perform pg_temp.ok(v2.fold_written('  الكتاب ', true) = v2.fold_written('كتاب', true),
    'a leading ال comes off the word');
  perform pg_temp.ok(v2.fold_written('مسؤول', true) = v2.fold_written('مسوول', true),
    'the hamza on a waw is folded to a waw');
  perform pg_temp.ok(v2.fold_written('ذَنَبُهُ', true) = v2.fold_written('ذنبه', true),
    'tashkeel and tatweel are stripped from both sides');
  perform pg_temp.ok(v2.written_answer_matches('["ذَنَبُهُ"]'::jsonb, 'ذنبه'),
    'a child typing without tashkeel is accepted');
  perform pg_temp.ok(v2.written_answer_matches('["أصحابي"]'::jsonb, 'اصحابي'),
    'the alef forms are folded');
  perform pg_temp.ok(v2.written_answer_matches('["مدرسة"]'::jsonb, 'مدرسه'),
    'the taa marbuta is folded to a haa');
  perform pg_temp.ok(v2.written_answer_matches('["على"]'::jsonb, 'علي'),
    'the alef maqsura is folded to a yaa');
  perform pg_temp.ok(v2.written_answer_matches('["ألعابي"]'::jsonb, 'العابي'),
    'the letters fold before the article comes off');
  perform pg_temp.ok(v2.written_answer_matches('["الألعاب"]'::jsonb, 'الالعاب'),
    'a double article folds the same way on both sides');
  perform pg_temp.ok(v2.written_answer_matches('["٨"]'::jsonb, '8'),
    'the two numeral systems are the same number');
  perform pg_temp.ok(v2.written_answer_matches('["571"]'::jsonb, '٥٧١'),
    'an Arabic-Indic digit answer is accepted for a plain one');
  perform pg_temp.ok(v2.written_answer_matches('["الكلب (الحيوان) / الكلاب"]'::jsonb, 'كلاب'),
    'a reference with a parenthetical and a slash accepts each piece');
  perform pg_temp.ok(v2.written_answer_matches('["1000"]'::jsonb, '1,000'),
    'a comma between digits is a thousands separator');
  perform pg_temp.ok(v2.written_answer_matches('["أحمد علي"]'::jsonb, 'أحمد، علي'),
    'any other comma separates words');
  perform pg_temp.ok(not v2.written_answer_matches('["الكتاب"]'::jsonb, 'القلم'),
    'a different word still fails');

  v_res := v2.submit_written_attempt(v_tok, v_right,
    (select accepted_answers->>0 from v2.questions where id = v_right) || '  ');
  perform pg_temp.ok((v_res->>'correct')::boolean,
    'a typed correct answer is scored correct on the server');
  perform pg_temp.ok((v_res->>'points')::integer > 0,
    'a typed correct answer earns points');

  v_res := v2.submit_written_attempt(v_tok, v_wrong, 'جواب غلط تمامًا');
  perform pg_temp.ok(not (v_res->>'correct')::boolean,
    'a typed wrong answer is scored wrong');
  perform pg_temp.ok((v_res->>'points')::integer = 0,
    'a typed wrong answer earns nothing');

  perform pg_temp.ok_raises(
    format('select v2.submit_written_attempt(%L, %L, %L)', v_tok, v_wrong, '   '),
    'not_allowed', 'a blank written answer is refused');

  perform pg_temp.ok_raises(
    format('select v2.submit_written_attempt(%L, %L, %L)', v_tok, v_choice, 'شيء'),
    'not_allowed', 'a written answer to a choice question is refused');

  perform pg_temp.ok_raises(
    format('select v2.submit_attempt(%L, %L, 0)', v_tok, v_right),
    'not_allowed', 'a choice answer to a written question is refused');

  -- The typed answer is stored, so a teacher can see what the child wrote.
  perform pg_temp.ok(
    (select written_answer from v2.attempts
      where student_id = v2.auth_student(v_tok) and question_id = v_right) is not null,
    'the typed answer is kept on the attempt');
end;
$$;

\echo 'all written checks passed'
