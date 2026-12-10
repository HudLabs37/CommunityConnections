-- Run after setup.sql. Adds senior-care resources, community ratings, agency-owned flag,
-- and category filtering + rating-boosted ranking.

alter table resources add column if not exists agency_owned boolean not null default false;

create table if not exists ratings (
  id bigint generated always as identity primary key,
  resource_id bigint not null references resources(id) on delete cascade,
  vote smallint not null check (vote in (-1, 1)),
  query text,
  created_at timestamptz not null default now()
);
alter table ratings enable row level security;
drop policy if exists "public insert ratings" on ratings;
create policy "public insert ratings" on ratings for insert with check (true);

-- Broaden existing seniors entry
update resources set keywords = keywords || ' aunt aunts uncle mom dad mother father care themselves alone frail'
 where name = 'Toronto Seniors Helpline' and keywords not like '%aunts%';

insert into resources (name, category, description, who_qualifies, phone, website, keywords)
select * from (values
 ('Ontario Health atHome (home care)', 'Home care', 'Government-funded personal support, nursing and homemaking at home for people who can no longer fully care for themselves.', 'Ontario residents with a valid health card who need care at home', '310-2222', 'https://ontariohealthathome.ca', 'senior seniors elderly aunt aunts uncle parent care themselves home care personal support psw bathing nursing frail disabled'),
 ('Meals on Wheels (Toronto community agencies)', 'Food', 'Hot or frozen meals delivered to the door by local non-profits, often with a friendly check-in.', 'Seniors and adults with disabilities who have trouble shopping or cooking', '416-217-2077', 'https://torontoseniorshelpline.ca', 'meals meal delivery food senior seniors elderly aunt aunts cook cooking hungry wheels'),
 ('Homemaking & cleaning help for seniors', 'Home care', 'Non-profit community support agencies offer subsidized light housekeeping, laundry and grocery help so seniors can stay at home.', 'Seniors and adults with disabilities', '416-217-2077', 'https://torontoseniorshelpline.ca', 'cleaning cleaner housekeeping homemaking laundry groceries senior seniors elderly aunt aunts home help chores'),
 ('City of Toronto Seniors Services & Long-Term Care', 'Seniors housing', 'City information on seniors programs, supportive housing and applying to long-term care homes.', 'Toronto seniors and families', '311', 'https://www.toronto.ca/community-people/housing-shelter/rental-housing-tenant-information/finding-housing/long-term-care/', 'senior seniors retirement long-term care nursing home housing aunt aunts elderly supportive living'),
 ('Old Age Security & GIS (Service Canada)', 'Income support', 'Monthly federal pension for people 65+, plus the Guaranteed Income Supplement for low-income seniors.', 'Canadians aged 65 and over', '1-800-277-9914', 'https://www.canada.ca/en/services/benefits/publicpensions/cpp/old-age-security.html', 'senior seniors retirement pension money income oas gis aunt aunts elderly 65 benefits')
) v(name, category, description, who_qualifies, phone, website, keywords)
where not exists (select 1 from resources r where r.name = v.name);

insert into steps (resource_id, step_no, instruction)
select r.id, s.step_no, s.instruction from resources r
join (values
 ('Ontario Health atHome (home care)',1,'Call 310-2222 (no area code) or ask the family doctor for a home care referral.'),
 ('Ontario Health atHome (home care)',2,'A care coordinator assesses needs by phone or a home visit. Have the health card ready.'),
 ('Ontario Health atHome (home care)',3,'You get a care plan (personal support, nursing, homemaking) at no cost if eligible.'),
 ('Meals on Wheels (Toronto community agencies)',1,'Call the Toronto Seniors Helpline at 416-217-2077 and ask for Meals on Wheels near the senior''s address.'),
 ('Meals on Wheels (Toronto community agencies)',2,'Share dietary needs and which days meals are needed.'),
 ('Meals on Wheels (Toronto community agencies)',3,'The local agency calls to set up delivery; fees are usually low and subsidies exist.'),
 ('Homemaking & cleaning help for seniors',1,'Call the Toronto Seniors Helpline at 416-217-2077 and ask for homemaking services.'),
 ('Homemaking & cleaning help for seniors',2,'Describe what help is needed (cleaning, laundry, groceries) and how often.'),
 ('Homemaking & cleaning help for seniors',3,'Ask about sliding-scale fees based on income.'),
 ('City of Toronto Seniors Services & Long-Term Care',1,'Call 311 or visit the City''s long-term care page.'),
 ('City of Toronto Seniors Services & Long-Term Care',2,'For long-term care, applications go through Ontario Health atHome (310-2222).'),
 ('City of Toronto Seniors Services & Long-Term Care',3,'Ask about supportive housing and seniors programs while you wait.'),
 ('Old Age Security & GIS (Service Canada)',1,'Check if you were auto-enrolled (Service Canada sends a letter the month after turning 64).'),
 ('Old Age Security & GIS (Service Canada)',2,'If not, apply online through My Service Canada Account or call 1-800-277-9914.'),
 ('Old Age Security & GIS (Service Canada)',3,'Apply for GIS too if income is low; file taxes every year to keep it.')
) as s(name, step_no, instruction) on s.name = r.name
where not exists (select 1 from steps x where x.resource_id = r.id);

drop function if exists find_resources(text, int);
drop function if exists find_resources(text, int, text);
create or replace function find_resources(problem text, max_results int default 5, filter_category text default null)
returns table (
  id bigint, name text, category text, description text, who_qualifies text,
  phone text, website text, agency_owned boolean, score real, upvotes bigint, downvotes bigint, steps jsonb
)
language sql stable security definer set search_path = public as $$
  with q as (
    select nullif(array_to_string(tsvector_to_array(to_tsvector('english', problem)), ' | '), '') as terms
  ), v as (
    select resource_id, count(*) filter (where vote = 1) as up, count(*) filter (where vote = -1) as down
    from ratings group by resource_id
  )
  select r.id, r.name, r.category, r.description, r.who_qualifies, r.phone, r.website, r.agency_owned,
         (coalesce(ts_rank(r.fts, to_tsquery('english', q.terms)), 0)
           + 0.02 * (coalesce(v.up,0) - coalesce(v.down,0)))::real as score,
         coalesce(v.up,0), coalesce(v.down,0),
         coalesce((select jsonb_agg(jsonb_build_object('step_no', s.step_no, 'instruction', s.instruction) order by s.step_no)
                   from steps s where s.resource_id = r.id), '[]'::jsonb) as steps
  from resources r cross join q left join v on v.resource_id = r.id
  where (filter_category is null and q.terms is not null and r.fts @@ to_tsquery('english', q.terms))
     or (filter_category is not null and r.category = filter_category)
  order by score desc
  limit max_results;
$$;
grant execute on function find_resources(text, int, text) to anon, authenticated;

create or replace function list_categories() returns setof text
language sql stable security definer set search_path = public as $$
  select distinct category from resources order by 1;
$$;
grant execute on function list_categories() to anon, authenticated;
