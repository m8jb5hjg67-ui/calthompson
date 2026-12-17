-- TABLE & TERRAIN: idempotent database setup
-- Run in Supabase SQL Editor. Safe to re-run; existing editorial rows are preserved.
-- The owner account is authorized by auth.uid(), not by client-side UI checks.

create table if not exists public.editorial_posts (
  id text primary key,
  content jsonb not null,
  status text not null default 'draft' check (status in ('draft','published','scheduled')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.article_comments (
  id uuid primary key default gen_random_uuid(),
  post_id text not null references public.editorial_posts(id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) between 1 and 60),
  body text not null check (char_length(trim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);

create table if not exists public.community_posts (
  id uuid primary key default gen_random_uuid(),
  display_name text not null check (char_length(trim(display_name)) between 1 and 60),
  title text not null check (char_length(trim(title)) between 1 and 120),
  body text not null check (char_length(trim(body)) between 1 and 4000),
  created_at timestamptz not null default now()
);

alter table public.editorial_posts enable row level security;
alter table public.article_comments enable row level security;
alter table public.community_posts enable row level security;

-- The Data API needs SQL privileges as well as RLS policies.
grant usage on schema public to anon, authenticated;
grant select on public.editorial_posts to anon, authenticated;
grant insert, update, delete on public.editorial_posts to authenticated;
grant select, insert on public.article_comments to anon, authenticated;
grant select, insert on public.community_posts to anon, authenticated;

-- Public visitors see published work. Only the owner sees drafts and scheduled work.
drop policy if exists "Public can read published editorial posts" on public.editorial_posts;
drop policy if exists "Owner can read all editorial posts" on public.editorial_posts;
drop policy if exists "Published posts are public; owner can read all" on public.editorial_posts;
create policy "Published posts are public; owner can read all"
on public.editorial_posts for select
to anon, authenticated
using (
  status = 'published'
  or (select auth.uid()) = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid
);

drop policy if exists "Only owner can create editorial posts" on public.editorial_posts;
create policy "Only owner can create editorial posts"
on public.editorial_posts for insert to authenticated
with check (
  (select auth.uid()) = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid
  and created_by = (select auth.uid())
);

drop policy if exists "Only owner can update editorial posts" on public.editorial_posts;
create policy "Only owner can update editorial posts"
on public.editorial_posts for update to authenticated
using ((select auth.uid()) = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid)
with check (
  (select auth.uid()) = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid
  and created_by = (select auth.uid())
);

drop policy if exists "Only owner can delete editorial posts" on public.editorial_posts;
create policy "Only owner can delete editorial posts"
on public.editorial_posts for delete to authenticated
using ((select auth.uid()) = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid);

drop policy if exists "Anyone can read comments" on public.article_comments;
create policy "Anyone can read comments"
on public.article_comments for select to anon, authenticated
using (true);

drop policy if exists "Anyone can comment on published posts" on public.article_comments;
create policy "Anyone can comment on published posts"
on public.article_comments for insert to anon, authenticated
with check (
  char_length(trim(display_name)) between 1 and 60
  and char_length(trim(body)) between 1 and 2000
  and exists (
    select 1 from public.editorial_posts p
    where p.id = post_id and p.status = 'published'
  )
);

drop policy if exists "Anyone can read Community posts" on public.community_posts;
create policy "Anyone can read Community posts"
on public.community_posts for select to anon, authenticated
using (true);

drop policy if exists "Anyone can submit Community posts" on public.community_posts;
create policy "Anyone can submit Community posts"
on public.community_posts for insert to anon, authenticated
with check (
  char_length(trim(display_name)) between 1 and 60
  and char_length(trim(title)) between 1 and 120
  and char_length(trim(body)) between 1 and 4000
);

create index if not exists editorial_posts_status_created_at_idx
on public.editorial_posts (status, created_at desc);
create index if not exists editorial_posts_created_by_idx
on public.editorial_posts (created_by);
create index if not exists article_comments_post_created_idx
on public.article_comments (post_id, created_at asc);
create index if not exists community_posts_created_at_idx
on public.community_posts (created_at desc);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists editorial_posts_set_updated_at on public.editorial_posts;
create trigger editorial_posts_set_updated_at
before update on public.editorial_posts
for each row execute function public.set_updated_at();

-- There are intentionally no public UPDATE or DELETE policies for comments or Community posts.


-- The Dispatch newsletter list. Public visitors may insert only the email column;
-- no public SELECT/UPDATE/DELETE access is granted. RLS restricts list reads/removal
-- to the designated owner. The personal unsubscribe RPC deletes only the row matched
-- by an unguessable, randomly generated per-subscriber UUID token.

create table if not exists public.newsletter_subscribers (
  id uuid primary key default gen_random_uuid(),
  email text not null unique,
  consent_at timestamptz not null default now(),
  consent_version text not null default 'newsletter-opt-in-v1',
  source text not null default 'website-footer',
  unsubscribe_token uuid not null unique default gen_random_uuid(),
  created_at timestamptz not null default now(),
  constraint newsletter_email_normalized check (email = lower(btrim(email))),
  constraint newsletter_email_length check (char_length(email) between 6 and 254),
  constraint newsletter_email_format check (email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+[.][A-Z]{2,}$')
);

alter table public.newsletter_subscribers enable row level security;
revoke all on table public.newsletter_subscribers from anon, authenticated;
grant insert (email) on table public.newsletter_subscribers to anon, authenticated;
grant select, delete on table public.newsletter_subscribers to authenticated;

drop policy if exists "Visitors can subscribe with a valid email" on public.newsletter_subscribers;
create policy "Visitors can subscribe with a valid email"
on public.newsletter_subscribers for insert
to anon, authenticated
with check (
  email = lower(btrim(email))
  and char_length(email) between 6 and 254
  and email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+[.][A-Z]{2,}$'
);

drop policy if exists "Only the publication owner can view newsletter subscribers" on public.newsletter_subscribers;
create policy "Only the publication owner can view newsletter subscribers"
on public.newsletter_subscribers for select
to authenticated
using ((select auth.uid()) = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid);

drop policy if exists "Only the publication owner can delete newsletter subscribers" on public.newsletter_subscribers;
create policy "Only the publication owner can delete newsletter subscribers"
on public.newsletter_subscribers for delete
to authenticated
using ((select auth.uid()) = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid);

create index if not exists newsletter_subscribers_created_at_idx
on public.newsletter_subscribers (created_at desc);

drop function if exists public.unsubscribe_newsletter(uuid);

create table if not exists public.newsletter_unsubscribe_requests (
  id uuid primary key default gen_random_uuid(),
  subscriber_token uuid not null,
  requested_at timestamptz not null default now()
);

alter table public.newsletter_unsubscribe_requests enable row level security;
revoke all on table public.newsletter_unsubscribe_requests from anon, authenticated;
grant insert (subscriber_token) on table public.newsletter_unsubscribe_requests to anon, authenticated;

drop policy if exists "Anyone can request a newsletter unsubscribe" on public.newsletter_unsubscribe_requests;
create policy "Anyone can request a newsletter unsubscribe"
on public.newsletter_unsubscribe_requests for insert
to anon, authenticated
with check (subscriber_token is not null);

create or replace function public.process_newsletter_unsubscribe_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $
begin
  delete from public.newsletter_subscribers
  where unsubscribe_token = new.subscriber_token;

  delete from public.newsletter_unsubscribe_requests
  where id = new.id;

  return null;
end;
$;

revoke all on function public.process_newsletter_unsubscribe_request() from public, anon, authenticated;

drop trigger if exists process_newsletter_unsubscribe_request on public.newsletter_unsubscribe_requests;
create trigger process_newsletter_unsubscribe_request
after insert on public.newsletter_unsubscribe_requests
for each row execute function public.process_newsletter_unsubscribe_request();
