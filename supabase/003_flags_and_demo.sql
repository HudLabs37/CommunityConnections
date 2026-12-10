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
