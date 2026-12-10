-- Community "steps that worked for me" + contact email for agencies that only take email.
alter table resources add column if not exists email text;

create table if not exists tips (
  id bigint generated always as identity primary key,
  resource_id bigint not null references resources(id) on delete cascade,
  body text not null check (char_length(body) between 10 and 1500),
  approved boolean not null default false,
  created_at timestamptz not null default now()
);
alter table tips enable row level security;
drop policy if exists "public insert tips" on tips;
drop policy if exists "public read approved tips" on tips;
create policy "public insert tips" on tips for insert with check (approved = false);
create policy "public read approved tips" on tips for select using (approved);

-- Demo: a local Meals on Wheels provider that asks for an email first
insert into resources (name, category, description, who_qualifies, phone, email, website, keywords)
select 'Meals on Wheels (North York community agency)', 'Food',
  'Local non-profit delivering hot and frozen meals to seniors in North York. They ask families to email first to start an intake.',
  'Seniors and adults with disabilities in North York', null, 'intake@example.org', 'https://torontoseniorshelpline.ca',
  'meals meal delivery food senior seniors elderly aunt aunts older getting aging north york yorkminster wheels cook'
where not exists (select 1 from resources where name = 'Meals on Wheels (North York community agency)');

insert into steps (resource_id, step_no, instruction)
select r.id, s.step_no, s.instruction from resources r
join (values
 (1,'Tap "Email them for me" below. We write the intake email for you with the senior''s needs and area.'),
 (2,'Add the senior''s name, address and dietary needs, then send.'),
 (3,'The agency replies to book a short intake call and set delivery days.')
) as s(step_no, instruction) on r.name = 'Meals on Wheels (North York community agency)'
where not exists (select 1 from steps x where x.resource_id = r.id);

-- A reviewed community tip so the demo shows one
insert into tips (resource_id, body, approved)
select id, 'Emailed on a Monday with my aunt''s address and that she is diabetic. They called back in 2 days and meals started the next week. Mention if they need frozen meals for weekends!', true
from resources where name = 'Meals on Wheels (North York community agency)'
and not exists (select 1 from tips t join resources r on r.id = t.resource_id where r.name = 'Meals on Wheels (North York community agency)');

drop function if exists find_resources(text, int, text);
create or replace function find_resources(problem text, max_results int default 5, filter_category text default null)
returns table (
  id bigint, name text, category text, description text, who_qualifies text,
  phone text, email text, website text, agency_owned boolean, score real, upvotes bigint, downvotes bigint, steps jsonb, tips jsonb
)
language sql stable security definer set search_path = public as $$
  with q as (
    select nullif(array_to_string(tsvector_to_array(to_tsvector('english', problem)), ' | '), '') as terms
  ), v as (
    select resource_id, count(*) filter (where vote = 1) as up, count(*) filter (where vote = -1) as down
    from ratings group by resource_id
  )
  select r.id, r.name, r.category, r.description, r.who_qualifies, r.phone, r.email, r.website, r.agency_owned,
         (coalesce(ts_rank(r.fts, to_tsquery('english', q.terms)), 0)
           + 0.02 * (coalesce(v.up,0) - coalesce(v.down,0)))::real as score,
         coalesce(v.up,0), coalesce(v.down,0),
         coalesce((select jsonb_agg(jsonb_build_object('step_no', s.step_no, 'instruction', s.instruction) order by s.step_no)
                   from steps s where s.resource_id = r.id), '[]'::jsonb),
         coalesce((select jsonb_agg(t.body order by t.created_at desc) from tips t where t.resource_id = r.id and t.approved), '[]'::jsonb)
  from resources r cross join q left join v on v.resource_id = r.id
  where not r.under_review and (
        (filter_category is null and q.terms is not null and r.fts @@ to_tsquery('english', q.terms))
     or (filter_category is not null and r.category = filter_category))
  order by score desc
  limit max_results;
$$;
grant execute on function find_resources(text, int, text) to anon, authenticated;
