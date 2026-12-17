-- TABLE & TERRAIN: secure publishing, public comments, and Community submissions
-- Run this entire file in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Only the Auth user below can create/edit/delete editorial posts.
-- Anyone (including signed-out visitors) can read published posts, comment, and submit Community posts.

create table if not exists public.editorial_posts (
  id text primary key,
  content jsonb not null,
  status text not null default 'draft' check (status in ('draft','published','scheduled')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.editorial_posts enable row level security;

drop policy if exists "Public can read published editorial posts" on public.editorial_posts;
create policy "Public can read published editorial posts"
on public.editorial_posts for select
using (status = 'published');

drop policy if exists "Owner can read all editorial posts" on public.editorial_posts;
create policy "Owner can read all editorial posts"
on public.editorial_posts for select to authenticated
using (auth.uid() = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid);

drop policy if exists "Only owner can create editorial posts" on public.editorial_posts;
create policy "Only owner can create editorial posts"
on public.editorial_posts for insert to authenticated
with check (
  auth.uid() = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid
  and created_by = auth.uid()
);

drop policy if exists "Only owner can update editorial posts" on public.editorial_posts;
create policy "Only owner can update editorial posts"
on public.editorial_posts for update to authenticated
using (auth.uid() = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid)
with check (
  auth.uid() = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid
  and created_by = auth.uid()
);

drop policy if exists "Only owner can delete editorial posts" on public.editorial_posts;
create policy "Only owner can delete editorial posts"
on public.editorial_posts for delete to authenticated
using (auth.uid() = '8b55038d-af8e-4019-b69b-67043c1bd6c3'::uuid);

create index if not exists editorial_posts_status_created_at_idx
on public.editorial_posts (status, created_at desc);

create table if not exists public.article_comments (
  id uuid primary key default gen_random_uuid(),
  post_id text not null references public.editorial_posts(id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) between 1 and 60),
  body text not null check (char_length(trim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);

alter table public.article_comments enable row level security;

drop policy if exists "Anyone can read comments" on public.article_comments;
create policy "Anyone can read comments"
on public.article_comments for select
using (true);

drop policy if exists "Anyone can comment on published posts" on public.article_comments;
create policy "Anyone can comment on published posts"
on public.article_comments for insert
with check (
  char_length(trim(display_name)) between 1 and 60
  and char_length(trim(body)) between 1 and 2000
  and exists (
    select 1 from public.editorial_posts p
    where p.id = post_id and p.status = 'published'
  )
);

create index if not exists article_comments_post_created_idx
on public.article_comments (post_id, created_at asc);

create table if not exists public.community_posts (
  id uuid primary key default gen_random_uuid(),
  display_name text not null check (char_length(trim(display_name)) between 1 and 60),
  title text not null check (char_length(trim(title)) between 1 and 120),
  body text not null check (char_length(trim(body)) between 1 and 4000),
  created_at timestamptz not null default now()
);

alter table public.community_posts enable row level security;

drop policy if exists "Anyone can read Community posts" on public.community_posts;
create policy "Anyone can read Community posts"
on public.community_posts for select
using (true);

drop policy if exists "Anyone can submit Community posts" on public.community_posts;
create policy "Anyone can submit Community posts"
on public.community_posts for insert
with check (
  char_length(trim(display_name)) between 1 and 60
  and char_length(trim(title)) between 1 and 120
  and char_length(trim(body)) between 1 and 4000
);

-- No public update/delete policies are created: visitors can submit, but cannot alter or remove posts.
