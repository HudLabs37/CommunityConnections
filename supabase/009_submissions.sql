-- "Add a community connection": anyone can suggest a resource or guide; volunteers review before it goes live.
create table if not exists submissions (
  id bigint generated always as identity primary key,
  kind text not null default 'resource' check (kind in ('resource', 'guide')),
  name text not null check (char_length(name) between 2 and 200),
  category text,
  description text not null check (char_length(description) between 5 and 2000),
  contact text,
  steps text,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now()
);
alter table submissions enable row level security;
drop policy if exists "public insert submissions" on submissions;
create policy "public insert submissions" on submissions for insert with check (status = 'pending');
grant insert on submissions to anon, authenticated;
