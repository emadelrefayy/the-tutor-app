-- v2.questions: أعمدة المصدر (source_kind / source_book / source_page)
-- كل جملة مستقلة وتشتغل لوحدها في SQL editor.

alter table v2.questions add column if not exists source_kind text;

alter table v2.questions add column if not exists source_book text;

alter table v2.questions add column if not exists source_page integer;

create index if not exists questions_source_kind_idx on v2.questions (source_kind);

comment on column v2.questions.source_kind is 'book_exercise | book_text | assessment | authored | legacy_unknown';
