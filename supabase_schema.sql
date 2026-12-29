-- =========================================================================
-- WhatsUp Database Schema on Supabase (Postgres + RLS + Realtime + Storage)
-- Run in Supabase Dashboard → SQL Editor → New Query → Run
-- =========================================================================

-- 1) Users table
create table if not exists public.whatsup_users (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null default 'User',
  email text,
  phone text,
  avatar_url text not null default '',
  activity_status text not null default 'Online' check (activity_status in ('Online', 'Offline')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_whatsup_users_phone on public.whatsup_users (phone);
create index if not exists idx_whatsup_users_email on public.whatsup_users (email);

alter table public.whatsup_users enable row level security;

drop policy if exists "whatsup_users_select_auth" on public.whatsup_users;
create policy "whatsup_users_select_auth" on public.whatsup_users
  for select to authenticated
  using (true);

drop policy if exists "whatsup_users_insert_own" on public.whatsup_users;
create policy "whatsup_users_insert_own" on public.whatsup_users
  for insert to authenticated
  with check ((select auth.uid()) = id);

drop policy if exists "whatsup_users_update_own" on public.whatsup_users;
create policy "whatsup_users_update_own" on public.whatsup_users
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- 2) Messages table (real-time 1-to-1 chat)
create table if not exists public.whatsup_messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.whatsup_users(id) on delete cascade,
  receiver_id uuid not null references public.whatsup_users(id) on delete cascade,
  content text not null default '',
  message_type text not null default 'text' check (message_type in ('text', 'image', 'video', 'audio', 'file')),
  media_url text,
  status text not null default 'sent' check (status in ('pending', 'sent', 'delivered', 'seen')),
  created_at timestamptz not null default now()
);

create index if not exists idx_whatsup_messages_receiver on public.whatsup_messages (receiver_id, created_at desc);
create index if not exists idx_whatsup_messages_sender on public.whatsup_messages (sender_id, created_at desc);

alter table public.whatsup_messages enable row level security;

drop policy if exists "whatsup_messages_select_participant" on public.whatsup_messages;
create policy "whatsup_messages_select_participant" on public.whatsup_messages
  for select to authenticated
  using ((select auth.uid()) = sender_id or (select auth.uid()) = receiver_id);

drop policy if exists "whatsup_messages_insert_sender" on public.whatsup_messages;
create policy "whatsup_messages_insert_sender" on public.whatsup_messages
  for insert to authenticated
  with check ((select auth.uid()) = sender_id);

drop policy if exists "whatsup_messages_update_receiver" on public.whatsup_messages;
create policy "whatsup_messages_update_receiver" on public.whatsup_messages
  for update to authenticated
  using ((select auth.uid()) = receiver_id)
  with check ((select auth.uid()) = receiver_id);

drop policy if exists "whatsup_messages_delete_participant" on public.whatsup_messages;
create policy "whatsup_messages_delete_participant" on public.whatsup_messages
  for delete to authenticated
  using ((select auth.uid()) = sender_id or (select auth.uid()) = receiver_id);

-- 3) Push Notification Tokens (FCM)
create table if not exists public.whatsup_fcm_tokens (
  user_id uuid primary key references public.whatsup_users(id) on delete cascade,
  token text not null,
  updated_at timestamptz not null default now()
);

alter table public.whatsup_fcm_tokens enable row level security;

drop policy if exists "whatsup_fcm_select_own" on public.whatsup_fcm_tokens;
create policy "whatsup_fcm_select_own" on public.whatsup_fcm_tokens
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "whatsup_fcm_insert_own" on public.whatsup_fcm_tokens;
create policy "whatsup_fcm_insert_own" on public.whatsup_fcm_tokens
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "whatsup_fcm_update_own" on public.whatsup_fcm_tokens;
create policy "whatsup_fcm_update_own" on public.whatsup_fcm_tokens
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "whatsup_fcm_delete_own" on public.whatsup_fcm_tokens;
create policy "whatsup_fcm_delete_own" on public.whatsup_fcm_tokens
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- 4) Enable Supabase Realtime for instant chat updates
do $$
begin
  alter publication supabase_realtime add table public.whatsup_messages;
exception when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.whatsup_users;
exception when duplicate_object then null;
end $$;

-- 5) Explicit Data API grants (always paired with RLS above)
grant select, insert, update on public.whatsup_users to authenticated;
grant select, insert, update, delete on public.whatsup_messages to authenticated;
grant select, insert, update, delete on public.whatsup_fcm_tokens to authenticated;

-- 6) Storage bucket for WhatsUp media (images, videos, voice notes, files)
insert into storage.buckets (id, name, public, file_size_limit)
values ('whatsup-media', 'whatsup-media', false, 26214400)
on conflict (id) do nothing;

drop policy if exists "whatsup_media_select_auth" on storage.objects;
create policy "whatsup_media_select_auth" on storage.objects
  for select to authenticated
  using (bucket_id = 'whatsup-media');

drop policy if exists "whatsup_media_insert_own" on storage.objects;
create policy "whatsup_media_insert_own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'whatsup-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists "whatsup_media_update_own" on storage.objects;
create policy "whatsup_media_update_own" on storage.objects
  for update to authenticated
  using (bucket_id = 'whatsup-media' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'whatsup-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- 7) Auto-create profile row when a user signs in via Google / Email
create or replace function public.handle_new_whatsup_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.whatsup_users (id, name, email, avatar_url)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name', split_part(new.email, '@', 1), 'User'),
    new.email,
    coalesce(new.raw_user_meta_data->>'avatar_url', new.raw_user_meta_data->>'picture', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_whatsup on auth.users;
create trigger on_auth_user_created_whatsup
  after insert on auth.users
  for each row execute function public.handle_new_whatsup_user();
