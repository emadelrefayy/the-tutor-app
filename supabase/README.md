# Database

Eleven migrations, run in order in the Supabase SQL editor (or with the Supabase
CLI, which runs them in filename order automatically).

| File | What it does |
| --- | --- |
| `20261218000100_schema.sql` | Schema `v2`, tables, constraints, indexes, row level security |
| `20261218000200_student_functions.sql` | Login, balance, boards, presence, content |
| `20261218000300_teacher_functions.sql` | Teacher key, roster, add student, reset PIN, retire |
| `20261218000400_seed_content.sql` | Starter subjects, characters, questions (pack version 2) |
| `20261219000100_scoring.sql` | Settings, attempts, attendance, and the scoring function |
| `20261219000200_weekly_ladder.sql` | Weekly board per grade and overall, medals, cups, streaks |
| `20261219000300_honour_board.sql` | Honour entries, the photo gates, the audit trail |
| `20261219000400_open_decisions.sql` | The open policy list as readable rows, and a way to set one |
| `20261219000500_ranking_from_attempts.sql` | Drops the old balance-based `leaderboard`; `weekly_board` is the ranking |
| `20261219000600_content_pack_3.sql` | The real term-two bank for grade one, as pack 3 (generated) |
| `20261219000700_teacher_screens.sql` | What the dashboard reads: the week board and the honour entries |

## The content pack

`assets/content/content_pack.json` is what the app ships with, and
`20261219000600_content_pack_3.sql` is the same content on the server. Both are
generated from the bank files by `tool/import_questions.dart`, never edited by
hand, so the app and the server cannot drift apart:

```
dart run tool/import_questions.dart /downloads
```

The importer refuses to write anything if one item is malformed (a duplicate id,
a correct index outside its choices, a difficulty outside 1 to 3, a subject that
is not in the pack). Pack 3 holds 487 grade-one questions from the four term-two
banks; the six starter questions stay in the table under pack 2 and are not part
of the live pack, so the app never shows them again.

Run the migration whenever the pack changes: the server scores an answer only
for a question in the live pack, so an app holding a newer bundled pack than the
server will play fine and score nothing.

## Term one, from the old game's bank

`tool/import_live_bank.dart` is prepared and not run. It reads the bank inside
the old game's release build and would write `20261219000800_content_pack_4_term1.sql`
as pack 4, with every question on term 1 and attached to a unit only, no lesson.
Term two keeps the lesson and unit structure it already has.

It is a dry run unless you pass `--write`, and it stops on the first malformed
item. The input shape is an assumption until the real file is here: the reader
accepts the same shape the term-two banks use, and on anything else it prints
the keys it actually found so the mapping is one edit.

One decision is still open and it is not mine to make: one pack is live at a
time, so term one and term two cannot both be live. Either the pack is switched
at the start of each term, or one pack carries both terms and the app picks by
the student's term. The importer can do either; nothing is generated yet.

## Where it lives

Everything is created inside the `v2` schema, never in `public`. The game that
is running today keeps its own tables where they are, and this version cannot
touch them: it creates nothing in `public`, alters nothing there, and reads
nothing from there.

Two one-time project settings make `v2` reachable. Neither is a table change:

1. **Exposed schemas.** In the Supabase dashboard, Settings → API → Exposed
   schemas must include `v2` alongside `public`. PostgREST refuses any request
   for a schema that is not on that list.
2. **The client sends the schema name.** The app passes `AppConfig.dbSchema`
   (`v2`) as `postgrestOptions`, which arrives as the `Accept-Profile: v2`
   header on every request. Nothing in the app calls `public`.

If the schema name ever changes, it changes in one place in the app and in the
first line of the first migration.

## The rules this schema enforces

**Nothing is readable directly.** Every table has row level security on and no
policy that would let a client key read it. `revoke all` is explicit. Every read
and write goes through a `security definer` function that checks a session token
or the teacher key itself.

**No table is reachable, not even for the pack version.** There is not one row
level security policy in the schema, and no table or column grant to a client
key. "Which pack is live?" is a function (`pack_version`) that returns four
fields, so the whole surface the publishable key can reach is a list of
functions, and each one checks identity itself.

**The app has no table client.** There is no query builder and no `from()` call
anywhere in the Dart code: every read and write is a function call. This is the
same shape as the game running today, which only ever talks to `/rest/v1/rpc`.

**There is one ranking, and it reads attempts.** `weekly_board` adds up the
`attempts` rows the server scored. The first version of `leaderboard` ranked
students by `balances.balance`, the number a phone sends, and it was dropped
rather than left beside the real one: two answers to "who is first" means the
weaker answer wins wherever a screen still calls it.

**Points are created by the server and nowhere else.** The app sends which
option a student chose, never how many points they earned. `submit_attempt`
looks the question up in the live pack, checks the student's grade, decides
right or wrong, applies the difficulty points and the hint cost from
`game_settings`, enforces the daily cap, and writes the row. No function takes a
point value from a client, and no leaderboard reads the balance stored on a
phone.

**A PIN never leaves the server.** `student_secrets.pin_hash` is bcrypt. The
login function compares it, and no function returns it. The short student
number is returned only by the teacher functions.

**A student row cannot be deleted while it has anything attached.** Every
reference is `on delete restrict` (balances, sessions, secrets, attempts,
honour entries) or `on delete set null` (login events). A hard delete fails
instead of silently taking the history with it — which is exactly what happened
when fifteen students' rows were removed by hand. Use `teacher_retire_student`.

**A photo of a child has two gates, in this order.** The guardian's consent is
recorded first (`teacher_record_consent`); without it a photo cannot be
submitted at all. Then the teacher approves it. Until both, the photo is not on
the board, and it only ever appears on the award card, never as a profile image.
Every step is a row in `honour_photo_events`, and withdrawing a photo clears its
path so the file can be deleted.

**Last write wins, and only for the practice balance.** `balances` stores
`client_updated_at` and `revision` from the device that made the change, and
`student_sync_balance` applies an update only when
`(excluded.client_updated_at, excluded.revision)` is greater than the stored
pair. Not `greatest(balance, new_balance)`: hints subtract, so the bigger number
is often the older one. This never applies to points, ranks or rewards.

## Functions the app calls

| Function | Who | Returns |
| --- | --- | --- |
| `student_login(name, number, pin)` | anyone | session token, name, grade |
| `student_logout(token)` | student | — |
| `student_balance(token)` | student | their balances, one row per grade |
| `student_sync_balance(token, grade, balance, client_updated_at, revision)` | student | the row that stands |
| `weekly_board(token, week_start, limit)` | student | the ranking: this week's points per grade and overall |
| `submit_attempt(token, question_id, chosen_index, hint_used)` | student | what the server decided: points, correct, duplicate, capped |
| `weekly_board(token, week_start, limit)` | student | this week's board per grade and overall |
| `student_week(token)` | student | own points, days, place, next medal |
| `student_attendance(token)` | student | days played, streak, stars |
| `student_cups(token)` | student | lifetime points from attempts, cups earned |
| `student_heartbeat(token)` | student | — |
| `online_students(token)` | student | who was seen in the last 90 seconds |
| `content_pack(token, schema_version)` | student | the active pack as JSON |
| `pack_version()` | anyone | the live pack's version number, nothing else |
| `honour_board(token)` | student | the whole board, grouped by grade |
| `student_honour(token)` | student | own entries, including a photo awaiting review |
| `student_submit_honour_photo(token, entry_id, path)` | student | the photo is pending |
| `student_withdraw_honour_photo(token, entry_id)` | student | withdrawn, path cleared |
| `set_teacher_key(key)` | once | — |
| `teacher_roster(key)` | teacher | roster with short numbers and PIN state |
| `teacher_add_student(key, name, grade)` | teacher | the new row, with its number |
| `teacher_reset_pin(key, student_id)` | teacher | — |
| `teacher_retire_student(key, student_id)` | teacher | — |
| `teacher_grant_honour(key, student_id, achievement, kind, week)` | teacher | the new entry |
| `teacher_honour_candidates(key, week)` | teacher | the signals, so the choice stays his |
| `teacher_record_consent(key, entry_id, ref)` | teacher | — |
| `teacher_review_honour_photo(key, entry_id, approve, reason)` | teacher | approved or rejected |
| `teacher_week_board(key, week_start)` | teacher | this week's points, days and correct count per student |
| `teacher_honour_entries(key)` | teacher | every honour entry, a photo waiting for a decision first |
| `teacher_settings(key)` | teacher | every setting with its value and kind |
| `teacher_set_setting(teacher_key, setting_key, value, kind)` | teacher | the value that now stands |

## Name and number matching

`norm_name` folds the Arabic letter variants children type differently
(أ إ آ ٱ → ا, ى → ي, ة → ه), collapses spaces and lowercases. `norm_number`
accepts Arabic-Indic digits (٠١٢٣٤٥٦٧٨٩), so a student on an Arabic keyboard
signs in without switching layouts.

Numbers are unique inside a grade, not across the school. If two students in
different grades share both a name and a number, the PIN decides; if both PINs
would match, the function refuses with `ambiguous_identity` rather than signing
in the wrong child. Passing `p_grade` narrows the search further.

## Rate limiting

Five wrong PINs on one student sets `locked_until = now() + 15 minutes`. The
lock is per student, and the counter clears on a successful login. Every attempt
lands in `login_events`, so patterns are visible after the fact.

## Checking it locally

`tests/scoring_checks.sql` runs the whole set against a throwaway database and
stops at the first thing that is not true. On a machine with Postgres and
pgcrypto installed, in a database where the migrations have been applied:

```
psql -d exam_night -v ON_ERROR_STOP=1 -f tests/scoring_checks.sql
```

It covers duplicate answers, the daily cap, a question from another grade, the
hint cost, the Cairo day and week boundary, shared ranks on equal points, cups
ignoring a forged balance, the consent and review gates, and the refusal to
delete a student.
