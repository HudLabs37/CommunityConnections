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
