-- All updates after setup.sql (002 + 003 + 004). Paste into Supabase SQL Editor and Run once.

-- ===== 002_features.sql =====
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

-- ===== 003_flags_and_demo.sql =====
-- Run after 002_features.sql. Community flagging (3 flags = pulled for moderator review)
-- and better matching for "getting older" style questions.

create table if not exists flags (
  id bigint generated always as identity primary key,
  resource_id bigint not null references resources(id) on delete cascade,
  reason text,
  created_at timestamptz not null default now()
);
alter table flags enable row level security;
drop policy if exists "public insert flags" on flags;
create policy "public insert flags" on flags for insert with check (true);

alter table resources add column if not exists under_review boolean not null default false;

create or replace function flag_threshold() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from flags where resource_id = new.resource_id) >= 3 then
    update resources set under_review = true where id = new.resource_id;
  end if;
  return new;
end $$;
drop trigger if exists flags_threshold on flags;
create trigger flags_threshold after insert on flags for each row execute function flag_threshold();


update resources set keywords = keywords || ' older getting aging age old help'
 where category in ('Home care','Seniors','Seniors housing') and keywords not like '%getting aging%';
update resources set keywords = keywords || ' older getting aging'
 where name in ('Meals on Wheels (Toronto community agencies)','Old Age Security & GIS (Service Canada)') and keywords not like '%getting aging%';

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
  where not r.under_review and (
        (filter_category is null and q.terms is not null and r.fts @@ to_tsquery('english', q.terms))
     or (filter_category is not null and r.category = filter_category))
  order by score desc
  limit max_results;
$$;
grant execute on function find_resources(text, int, text) to anon, authenticated;

-- ===== 004_volunteer.sql =====
-- Volunteer opportunities: "I want to volunteer this Saturday"
insert into resources (name, category, description, who_qualifies, phone, website, keywords)
select * from (values
 ('Volunteer Toronto', 'Volunteer', 'Toronto''s volunteer centre: search hundreds of one-day and ongoing volunteer roles across the city.', 'Anyone who wants to give their time', null, 'https://www.volunteertoronto.ca', 'volunteer volunteering give back help out donate time day weekend saturday sunday today tomorrow community service hours'),
 ('Daily Bread Food Bank volunteering', 'Volunteer', 'Sort and pack food for Toronto food banks. Single shifts available, great for individuals and groups.', 'Ages 14+ (younger with an adult); no experience needed', '416-203-0050', 'https://www.dailybread.ca/volunteer/', 'volunteer volunteering food bank sort pack shift day weekend saturday group give back help out hours'),
 ('Second Harvest volunteering', 'Volunteer', 'Help rescue surplus food and get it to community organizations across Toronto.', 'Anyone who wants to help fight food waste and hunger', null, 'https://www.secondharvest.ca/get-involved/volunteer', 'volunteer volunteering food rescue waste give back help out day weekend shift')
) v(name, category, description, who_qualifies, phone, website, keywords)
where not exists (select 1 from resources r where r.name = v.name);

insert into steps (resource_id, step_no, instruction)
select r.id, s.step_no, s.instruction from resources r
join (values
 ('Volunteer Toronto',1,'Go to volunteertoronto.ca and open "Find a volunteer opportunity".'),
 ('Volunteer Toronto',2,'Filter by date, neighbourhood and cause (seniors, food, newcomers...).'),
 ('Volunteer Toronto',3,'Click Apply on a role and watch your email for the organization''s reply.'),
 ('Daily Bread Food Bank volunteering',1,'Go to dailybread.ca/volunteer and create a volunteer account.'),
 ('Daily Bread Food Bank volunteering',2,'Pick an open shift on the day you want.'),
 ('Daily Bread Food Bank volunteering',3,'Arrive 15 minutes early in closed-toe shoes.'),
 ('Second Harvest volunteering',1,'Visit secondharvest.ca and open Get Involved › Volunteer.'),
 ('Second Harvest volunteering',2,'Sign up and choose an available shift.'),
 ('Second Harvest volunteering',3,'Confirm by email and show up ready to help.')
) as s(name, step_no, instruction) on s.name = r.name
where not exists (select 1 from steps x where x.resource_id = r.id);

-- ===== 005_clicks.sql =====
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

-- ===== 006_tips_email.sql =====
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

-- ===== 007_saved_searches.sql =====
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

-- ===== 008_donations.sql =====
-- Donation / drop-off resources ("I want to find a donation centre near me that takes a TV")
insert into resources (name, category, description, who_qualifies, phone, website, keywords)
select * from (values
 ('City of Toronto Community Environment Days', 'Donate & recycle', 'Free seasonal events in every ward where you can drop off electronics (TVs, computers), household goods for reuse, and hazardous waste.', 'Toronto residents', '311', 'https://www.toronto.ca/services-payments/recycling-organics-garbage/houshold-hazardous-waste/environment-days/', 'donate donation drop off dropoff tv television electronics computer laptop recycle get rid old near me centre center household items'),
 ('City of Toronto Drop-off Depots', 'Donate & recycle', 'Year-round City depots that accept electronics like TVs, plus other items you cannot put in curbside bins.', 'Toronto residents', '311', 'https://www.toronto.ca/services-payments/recycling-organics-garbage/garbage/drop-off-depots/', 'donate drop off dropoff tv television electronics recycle depot get rid old near me centre center'),
 ('Habitat for Humanity GTA ReStore', 'Donate & recycle', 'Donate furniture, appliances and building materials; sales fund affordable housing. Free pickup for larger items.', 'Anyone with gently used home items', null, 'https://habitatgta.ca/restore/', 'donate donation furniture appliances couch table home goods pickup restore habitat near me centre center give away'),
 ('The Salvation Army Thrift Store', 'Donate & recycle', 'Donate clothing and household items at stores across Toronto; proceeds support community programs.', 'Anyone with gently used items', null, 'https://www.thriftstore.ca', 'donate donation clothes clothing household items thrift store near me centre center give away')
) v(name, category, description, who_qualifies, phone, website, keywords)
where not exists (select 1 from resources r where r.name = v.name);

insert into steps (resource_id, step_no, instruction)
select r.id, s.step_no, s.instruction from resources r
join (values
 ('City of Toronto Community Environment Days',1,'Open the Community Environment Days page (or call 311) and find the next event in your ward.'),
 ('City of Toronto Community Environment Days',2,'Check the accepted items list. Electronics like TVs are accepted.'),
 ('City of Toronto Community Environment Days',3,'Bring your items on the day; drop-off is free.'),
 ('City of Toronto Drop-off Depots',1,'Open the Drop-off Depots page (or call 311) and pick the closest depot.'),
 ('City of Toronto Drop-off Depots',2,'Check its hours and the electronics it accepts.'),
 ('City of Toronto Drop-off Depots',3,'Drive or carry the TV in; staff will show you where it goes.'),
 ('Habitat for Humanity GTA ReStore',1,'Check the ReStore website for what they accept. Call ahead to ask about TVs and electronics.'),
 ('Habitat for Humanity GTA ReStore',2,'Book a free pickup online for large items, or drop off at the nearest ReStore.'),
 ('Habitat for Humanity GTA ReStore',3,'Ask for a donation receipt if you want one.'),
 ('The Salvation Army Thrift Store',1,'Find your nearest store on thriftstore.ca.'),
 ('The Salvation Army Thrift Store',2,'Check donation hours and call ahead about electronics.'),
 ('The Salvation Army Thrift Store',3,'Drop items at the donation door.')
) as s(name, step_no, instruction) on s.name = r.name
where not exists (select 1 from steps x where x.resource_id = r.id);

-- ===== 009_submissions.sql =====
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

-- ===== 010_verified_reviews.sql =====
-- "Verified by community" badge + seeded demo ratings/comments.
alter table resources add column if not exists community_verified boolean not null default false;
alter table tips add column if not exists is_demo boolean not null default false;

update resources set community_verified = true where name in (
 '211 Toronto','Daily Bread Food Bank','Toronto Shelter Central Intake','Ontario Works','Legal Aid Ontario',
 '9-8-8 Suicide Crisis Helpline','Health811','Kids Help Phone','Toronto Seniors Helpline',
 'Ontario Health atHome (home care)','Old Age Security & GIS (Service Canada)','Meals on Wheels (Toronto community agencies)',
 'City of Toronto Community Environment Days','Volunteer Toronto','Homemaking & cleaning help for seniors');

-- Demo ratings (only seeded once)
insert into ratings (resource_id, vote)
select r.id, v.vote from resources r
cross join lateral (select case when g % 9 = 0 then -1 else 1 end as vote from generate_series(1, 6 + (r.id % 9)::int) g) v
where r.community_verified and not exists (select 1 from ratings x where x.resource_id = r.id);

-- Demo comments
insert into tips (resource_id, body, approved, is_demo)
select r.id, c.body, true, true from resources r
join (values
 ('Daily Bread Food Bank','Found a food bank 10 minutes from my place. Nobody asked awkward questions and they had fresh produce.'),
 ('Daily Bread Food Bank','Tip: go early in the day. Bring your own bags.'),
 ('Ontario Health atHome (home care)','Called 310-2222 for my mom. Coordinator visited within a week and set up a PSW twice a week.'),
 ('Homemaking & cleaning help for seniors','My aunt gets help with laundry and cleaning every other week, sliding scale made it affordable.'),
 ('Toronto Seniors Helpline','One call and they connected us to meals AND a day program. Saved me hours of googling.'),
 ('City of Toronto Community Environment Days','Dropped off an old TV and a printer, took 5 minutes. Check the date for your ward first.'),
 ('Ontario Works','Online application took about 40 minutes. Caseworker called back in 4 days.'),
 ('Volunteer Toronto','Found a one-day Saturday shift at a food bank in under 10 minutes.'),
 ('211 Toronto','Didn''t know where to start. They gave me three numbers and one of them was exactly right.')
) as c(name, body) on c.name = r.name
where not exists (select 1 from tips t where t.resource_id = r.id and t.is_demo);

drop function if exists find_resources(text, int);
drop function if exists find_resources(text, int, text);
create or replace function find_resources(problem text, max_results int default 5, filter_category text default null)
returns table (
  id bigint, name text, category text, description text, who_qualifies text,
  phone text, email text, website text, agency_owned boolean, community_verified boolean,
  score real, upvotes bigint, downvotes bigint, steps jsonb, tips jsonb
)
language sql stable security definer set search_path = public as $$
  with q as (
    select nullif(array_to_string(tsvector_to_array(to_tsvector('english', problem)), ' | '), '') as terms
  ), v as (
    select resource_id, count(*) filter (where vote = 1) as up, count(*) filter (where vote = -1) as down
    from ratings group by resource_id
  )
  select r.id, r.name, r.category, r.description, r.who_qualifies, r.phone, r.email, r.website, r.agency_owned, r.community_verified,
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

-- ===== 011_map.sql =====
-- Approximate map locations for listings with a physical, public location.
alter table resources add column if not exists lat double precision;
alter table resources add column if not exists lng double precision;
update resources set lat = 43.6025, lng = -79.5060 where name = 'Daily Bread Food Bank' and lat is null;
update resources set lat = 43.6025, lng = -79.5060 where name = 'Daily Bread Food Bank volunteering' and lat is null;
update resources set lat = 43.6717, lng = -79.3866 where name = 'Toronto Public Library' and lat is null;
update resources set lat = 43.6698, lng = -79.3795 where name = 'Gerstein Crisis Centre' and lat is null;
update resources set lat = 43.6556, lng = -79.3830 where name = 'Legal Aid Ontario' and lat is null;
update resources set lat = 43.6534, lng = -79.3841 where name in ('City of Toronto Seniors Services & Long-Term Care', 'Toronto Fair Pass', 'Toronto Rent Bank') and lat is null;
update resources set lat = 43.7615, lng = -79.4111 where name = 'Meals on Wheels (North York community agency)' and lat is null;
grant select on resources to anon, authenticated;

-- ===== Grants (new Supabase projects don't auto-grant the API roles; RLS still applies) =====
grant usage on schema public to anon, authenticated;
grant select on resources, steps, tips to anon, authenticated;
grant insert on searches, ratings, clicks, tips to anon, authenticated;
grant insert on flags to authenticated;
grant select, insert, delete on saved_searches to authenticated;
grant usage, select on all sequences in schema public to anon, authenticated;
grant execute on all functions in schema public to anon, authenticated;

-- ===== 012_reports_signin.sql =====
-- Reports require sign-in; demo "Agency verified" listings.
drop policy if exists "public insert flags" on flags;
drop policy if exists "signed-in insert flags" on flags;
create policy "signed-in insert flags" on flags for insert to authenticated with check (true);
revoke insert on flags from anon;
grant insert on flags to authenticated;
update resources set agency_owned = true where name in ('211 Toronto', 'Ontario Health atHome (home care)', 'Volunteer Toronto');

-- ===== 013_auth_hours_agency.sql =====
-- Sign-in required to contribute, rate limits, opening hours, agency dashboard.

-- 1) Contributions require sign-in and are tied to the user (never shown publicly).
alter table ratings add column if not exists user_id uuid default auth.uid();
alter table tips add column if not exists user_id uuid default auth.uid();
alter table submissions add column if not exists user_id uuid default auth.uid();
alter table flags add column if not exists user_id uuid default auth.uid();
create unique index if not exists ratings_one_per_user on ratings (resource_id, user_id) where user_id is not null;
create unique index if not exists flags_one_per_user on flags (resource_id, user_id) where user_id is not null;

drop policy if exists "public insert ratings" on ratings;
drop policy if exists "signed-in insert ratings" on ratings;
create policy "signed-in insert ratings" on ratings for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "public insert tips" on tips;
drop policy if exists "signed-in insert tips" on tips;
create policy "signed-in insert tips" on tips for insert to authenticated with check (approved = false and user_id = auth.uid());
drop policy if exists "public insert submissions" on submissions;
drop policy if exists "signed-in insert submissions" on submissions;
create policy "signed-in insert submissions" on submissions for insert to authenticated with check (status = 'pending' and user_id = auth.uid());
drop policy if exists "signed-in insert flags" on flags;
create policy "signed-in insert flags" on flags for insert to authenticated with check (user_id = auth.uid());
revoke insert on ratings, tips, submissions, flags from anon;
grant insert on ratings, tips, submissions, flags to authenticated;

-- Rate limit: max 20 contributions of each kind per user per hour.
create or replace function rate_limit() returns trigger
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if auth.uid() is null then return new; end if;
  execute format('select count(*) from %I where user_id = $1 and created_at > now() - interval ''1 hour''', TG_TABLE_NAME)
    into n using auth.uid();
  if n >= 20 then raise exception 'Too many submissions. Please try again in an hour.'; end if;
  return new;
end $$;
drop trigger if exists rl_ratings on ratings;      create trigger rl_ratings before insert on ratings for each row execute function rate_limit();
drop trigger if exists rl_tips on tips;            create trigger rl_tips before insert on tips for each row execute function rate_limit();
drop trigger if exists rl_submissions on submissions; create trigger rl_submissions before insert on submissions for each row execute function rate_limit();
drop trigger if exists rl_flags on flags;          create trigger rl_flags before insert on flags for each row execute function rate_limit();

-- 2) Opening hours (typical hours; always confirm). Days: 0=Sun .. 6=Sat. Toronto time.
alter table resources add column if not exists is_24_7 boolean not null default false;
alter table resources add column if not exists open_days int[];
alter table resources add column if not exists open_time time;
alter table resources add column if not exists close_time time;
update resources set is_24_7 = true where name in ('211 Toronto','Toronto Shelter Central Intake','9-8-8 Suicide Crisis Helpline','Gerstein Crisis Centre','Kids Help Phone','Assaulted Women''s Helpline','Health811');
update resources set open_days = '{1,2,3,4,5}', open_time = '09:00', close_time = '17:00'
 where not is_24_7 and open_days is null and category not in ('Volunteer','Donate & recycle') and name <> 'Toronto Public Library';
update resources set open_days = '{1,2,3,4,5,6}', open_time = '09:00', close_time = '20:30' where name = 'Toronto Public Library' and open_days is null;
update resources set open_days = '{1,2,3,4,5,6}', open_time = '09:00', close_time = '17:00' where category in ('Volunteer','Donate & recycle') and open_days is null;

-- 3) Agency dashboard: agencies claim a listing; an admin approves; owners edit hours/contact and see clicks.
create table if not exists agency_owners (
  id bigint generated always as identity primary key,
  user_id uuid not null default auth.uid(),
  resource_id bigint not null references resources(id) on delete cascade,
  approved boolean not null default false,
  created_at timestamptz not null default now(),
  unique (user_id, resource_id)
);
alter table agency_owners enable row level security;
drop policy if exists "own claims read" on agency_owners;
drop policy if exists "own claims insert" on agency_owners;
create policy "own claims read" on agency_owners for select to authenticated using (user_id = auth.uid());
create policy "own claims insert" on agency_owners for insert to authenticated with check (user_id = auth.uid() and approved = false);
grant select, insert on agency_owners to authenticated;

create or replace function my_agency_listings()
returns table (id bigint, name text, phone text, website text, description text, is_24_7 boolean,
               open_days int[], open_time time, close_time time, approved boolean,
               calls bigint, website_visits bigint, worked bigint, searches_shown bigint)
language sql stable security definer set search_path = public as $$
  select r.id, r.name, r.phone, r.website, r.description, r.is_24_7, r.open_days, r.open_time, r.close_time, o.approved,
    (select count(*) from clicks c where c.resource_id = r.id and c.kind = 'call' and o.approved),
    (select count(*) from clicks c where c.resource_id = r.id and c.kind = 'website' and o.approved),
    (select count(*) from ratings x where x.resource_id = r.id and x.vote = 1 and o.approved),
    (select count(*) from searches s where s.top_resource_id = r.id and o.approved)
  from agency_owners o join resources r on r.id = o.resource_id
  where o.user_id = auth.uid();
$$;
grant execute on function my_agency_listings() to authenticated;

create or replace function agency_update_listing(p_id bigint, p_phone text, p_website text, p_description text,
  p_is_24_7 boolean, p_open_days int[], p_open_time time, p_close_time time)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from agency_owners where user_id = auth.uid() and resource_id = p_id and approved) then
    raise exception 'Not an approved owner of this listing';
  end if;
  update resources set phone = p_phone, website = p_website, description = p_description, is_24_7 = p_is_24_7,
    open_days = p_open_days, open_time = p_open_time, close_time = p_close_time, agency_owned = true
  where id = p_id;
end $$;
revoke execute on function agency_update_listing(bigint, text, text, text, boolean, int[], time, time) from anon;
grant execute on function agency_update_listing(bigint, text, text, text, boolean, int[], time, time) to authenticated;

-- find_resources now also returns hours
drop function if exists find_resources(text, int);
drop function if exists find_resources(text, int, text);
create or replace function find_resources(problem text, max_results int default 5, filter_category text default null)
returns table (
  id bigint, name text, category text, description text, who_qualifies text,
  phone text, email text, website text, agency_owned boolean, community_verified boolean,
  is_24_7 boolean, open_days int[], open_time time, close_time time,
  score real, upvotes bigint, downvotes bigint, steps jsonb, tips jsonb
)
language sql stable security definer set search_path = public as $$
  with q as (
    select nullif(array_to_string(tsvector_to_array(to_tsvector('english', problem)), ' | '), '') as terms
  ), v as (
    select resource_id, count(*) filter (where vote = 1) as up, count(*) filter (where vote = -1) as down
    from ratings group by resource_id
  )
  select r.id, r.name, r.category, r.description, r.who_qualifies, r.phone, r.email, r.website, r.agency_owned, r.community_verified,
         r.is_24_7, r.open_days, r.open_time, r.close_time,
         (coalesce(ts_rank(r.fts, to_tsquery('english', q.terms)), 0)
           + 0.02 * (coalesce(v.up,0) - coalesce(v.down,0)))::real as score,
         coalesce(v.up,0), coalesce(v.down,0),
         coalesce((select jsonb_agg(jsonb_build_object('step_no', s.step_no, 'instruction', s.instruction) order by s.step_no)
                   from steps s where s.resource_id = r.id), '[]'::jsonb),
         coalesce((select jsonb_agg(jsonb_build_object('body', t.body, 'demo', t.is_demo) order by t.created_at desc) from tips t where t.resource_id = r.id and t.approved), '[]'::jsonb)
  from resources r cross join q left join v on v.resource_id = r.id
  where not r.under_review and (
        (filter_category is null and q.terms is not null and r.fts @@ to_tsquery('english', q.terms))
     or (filter_category is not null and r.category = filter_category))
  order by score desc
  limit max_results;
$$;
grant execute on function find_resources(text, int, text) to anon, authenticated;
