-- Signed-in users keep their searches (Supabase Auth + RLS: you only see your own).
create table if not exists saved_searches (
  id bigint generated always as identity primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  query text not null,
  area text,
  created_at timestamptz not null default now()
);
alter table saved_searches enable row level security;
drop policy if exists "own saved searches select" on saved_searches;
drop policy if exists "own saved searches insert" on saved_searches;
drop policy if exists "own saved searches delete" on saved_searches;
create policy "own saved searches select" on saved_searches for select to authenticated using (user_id = auth.uid());
create policy "own saved searches insert" on saved_searches for insert to authenticated with check (user_id = auth.uid());
create policy "own saved searches delete" on saved_searches for delete to authenticated using (user_id = auth.uid());
