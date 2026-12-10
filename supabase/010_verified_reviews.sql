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
