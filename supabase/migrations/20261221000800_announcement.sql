-- إعلان من السيرفر بيظهر في الرئيسية، وبيتقرا من الكاش لو النت قطع.
--
-- اللعبة القديمة كانت بتنزّل إعلان واحد (عنوان + نص + لينك اختياري). نفس الشكل
-- هنا: صف واحد نشط، والأحدث هو اللي بيظهر. اللينك لازم http أو https، وأي
-- حاجة تانية بتترمي (عشان ما يبقى فيه لينكات جوه التطبيق من مصدر مش متحكم فيه).

create table if not exists v2.announcements (
  id           uuid primary key default gen_random_uuid(),
  title        text not null,
  body         text not null default '',
  link         text,
  is_active    boolean not null default true,
  published_at timestamptz not null default now(),
  created_at   timestamptz not null default now()
);

alter table v2.announcements enable row level security;
revoke all on v2.announcements from anon, authenticated;

-- اللينك المسموح: http أو https بس.
alter table v2.announcements drop constraint if exists announcements_link_ok;
alter table v2.announcements
  add constraint announcements_link_ok
  check (link is null or link ~* '^https?://[^[:space:]]+$');

create index if not exists announcements_active_idx
  on v2.announcements (published_at desc)
  where is_active;

-- الإعلان الحالي: الأحدث النشط، أو null لو مفيش.
create or replace function v2.announcement()
returns jsonb
language sql
security definer
set search_path = v2, extensions
as $$
  select jsonb_build_object(
           'id', a.id,
           'title', a.title,
           'body', a.body,
           'link', a.link,
           'published_at', a.published_at
         )
    from v2.announcements a
   where a.is_active
   order by a.published_at desc
   limit 1;
$$;

grant execute on function v2.announcement() to anon, authenticated;
