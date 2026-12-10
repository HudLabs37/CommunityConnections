-- Agency metrics: count Call / Website clicks per listing, and remember the searcher's area.
create table if not exists clicks (
  id bigint generated always as identity primary key,
  resource_id bigint not null references resources(id) on delete cascade,
  kind text not null check (kind in ('call', 'website')),
  area text,
  created_at timestamptz not null default now()
);
alter table clicks enable row level security;
drop policy if exists "public insert clicks" on clicks;
create policy "public insert clicks" on clicks for insert with check (true);
alter table searches add column if not exists area text;

-- Per-agency dashboard view (for the agency subscription tier; not exposed to anon).
create or replace view agency_click_stats as
select r.id, r.name, count(*) filter (where c.kind = 'call') as calls,
       count(*) filter (where c.kind = 'website') as website_visits, max(c.created_at) as last_click
from resources r left join clicks c on c.resource_id = r.id group by r.id, r.name;
revoke all on agency_click_stats from anon, authenticated;
