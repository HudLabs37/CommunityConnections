-- Community Resource Finder: run this whole file once in Supabase Dashboard > SQL Editor.

create table if not exists resources (
  id bigint generated always as identity primary key,
  name text not null,
  category text not null,
  description text not null,
  who_qualifies text,
  phone text,
  website text,
  keywords text not null default '',
  fts tsvector generated always as (
    setweight(to_tsvector('english', coalesce(keywords,'')), 'A') ||
    setweight(to_tsvector('english', name || ' ' || category), 'B') ||
    setweight(to_tsvector('english', description || ' ' || coalesce(who_qualifies,'')), 'C')
  ) stored
);
create index if not exists resources_fts_idx on resources using gin (fts);

create table if not exists steps (
  id bigint generated always as identity primary key,
  resource_id bigint not null references resources(id) on delete cascade,
  step_no int not null,
  instruction text not null
);

-- Anonymous searches are logged so you can show "what people need" stats.
create table if not exists searches (
  id bigint generated always as identity primary key,
  query text not null,
  top_resource_id bigint references resources(id),
  created_at timestamptz not null default now()
);

alter table resources enable row level security;
alter table steps enable row level security;
alter table searches enable row level security;
drop policy if exists "public read resources" on resources;
drop policy if exists "public read steps" on steps;
drop policy if exists "public insert searches" on searches;
create policy "public read resources" on resources for select using (true);
create policy "public read steps" on steps for select using (true);
create policy "public insert searches" on searches for insert with check (true);

-- Turns plain English ("I lost my job and can't pay rent") into an OR full-text query
-- and returns the best matching resources with their steps.
create or replace function find_resources(problem text, max_results int default 3)
returns table (
  id bigint, name text, category text, description text, who_qualifies text,
  phone text, website text, score real, steps jsonb
)
language sql stable security invoker as $$
  with q as (
    select nullif(array_to_string(tsvector_to_array(to_tsvector('english', problem)), ' | '), '') as terms
  )
  select r.id, r.name, r.category, r.description, r.who_qualifies, r.phone, r.website,
         ts_rank(r.fts, to_tsquery('english', q.terms)) as score,
         coalesce((select jsonb_agg(jsonb_build_object('step_no', s.step_no, 'instruction', s.instruction) order by s.step_no)
                   from steps s where s.resource_id = r.id), '[]'::jsonb) as steps
  from resources r, q
  where q.terms is not null and r.fts @@ to_tsquery('english', q.terms)
  order by score desc
  limit max_results;
$$;
grant execute on function find_resources(text, int) to anon, authenticated;

-- ---------- Seed data: Toronto resources (verify details before real-world use) ----------
truncate steps, searches, resources restart identity cascade;

insert into resources (name, category, description, who_qualifies, phone, website, keywords) values
('211 Toronto', 'General help', 'Free, confidential 24/7 helpline that connects you to community, social, health and government services in 150+ languages.', 'Anyone in Toronto', '211', 'https://211central.ca', 'help confused services support information referral other'),
('Daily Bread Food Bank', 'Food', 'Find a free food bank or meal program near you across Toronto.', 'Anyone in Toronto who needs food', '416-203-0050', 'https://www.dailybread.ca/need-food/', 'food hungry groceries eat meal starving bank kids feed money broke'),
('Toronto Shelter Central Intake', 'Housing', 'Finds you an emergency shelter bed tonight, 24 hours a day.', 'Anyone experiencing or at risk of homelessness', '416-338-4766', 'https://www.toronto.ca/community-people/housing-shelter/emergency-shelter-help/', 'homeless shelter bed sleep tonight evicted street nowhere stay kicked out'),
('Toronto Rent Bank', 'Housing', 'Interest-free help to cover rent arrears or a rent deposit so you can stay housed.', 'Low-income Toronto renters at risk of eviction', '311', 'https://www.toronto.ca/community-people/employment-social-support/housing-support/rent-bank/', 'rent arrears eviction behind late pay landlord deposit afford money'),
('Federation of Metro Tenants'' Associations Tenant Hotline', 'Housing', 'Free advice for renters about evictions, repairs, rent increases and landlord problems.', 'Any Toronto tenant', '416-921-9494', 'https://www.torontotenants.org', 'landlord tenant eviction repairs rent increase notice n12 n4 mold heat'),
('Ontario Works', 'Income support', 'Monthly financial help for basic needs and shelter, plus help finding a job.', 'Ontario residents in financial need', '416-338-8888', 'https://www.ontario.ca/page/apply-ontario-works', 'money income job lost unemployed welfare broke bills pay assistance'),
('Employment Ontario', 'Jobs', 'Free job search help, resume support, training and apprenticeships.', 'Ontario residents looking for work', '1-800-387-5656', 'https://www.ontario.ca/page/employment-ontario', 'job work unemployed resume hired training career laid off fired'),
('Legal Aid Ontario', 'Legal', 'Free legal help for people with low income: family, criminal, immigration, refugee and housing law.', 'Low-income Ontario residents', '1-800-668-8258', 'https://www.legalaid.on.ca', 'lawyer legal court arrested charged custody divorce immigration refugee sued'),
('9-8-8 Suicide Crisis Helpline', 'Mental health', 'Call or text 9-8-8 any time for free, confidential support from trained crisis responders.', 'Anyone in Canada', '988', 'https://988.ca', 'suicide crisis kill myself die hopeless depressed panic emergency mental'),
('Gerstein Crisis Centre', 'Mental health', '24/7 mental health crisis phone line and mobile crisis support in Toronto.', 'Adults in Toronto in crisis', '416-929-5200', 'https://gersteincentre.org', 'mental health crisis anxiety depressed stressed overwhelmed addiction substance'),
('Kids Help Phone', 'Youth', 'Free 24/7 counselling for young people by phone or text.', 'Children and youth up to 29', '1-800-668-6868', 'https://kidshelpphone.ca', 'kid teen youth student bullied school parents lonely sad young'),
('Assaulted Women''s Helpline', 'Safety', '24/7 crisis line for women experiencing abuse, with safety planning and shelter referrals.', 'Women experiencing abuse', '416-863-0511', 'https://www.awhl.org', 'abuse violence partner hit unsafe domestic scared afraid women'),
('Health811', 'Health', 'Free 24/7 health advice from a registered nurse, and help finding a doctor or clinic.', 'Anyone in Ontario', '811', 'https://health811.ontario.ca', 'sick doctor nurse health clinic medical hurt fever symptoms family doctor'),
('Toronto Fair Pass', 'Transit', 'Discounted TTC fares for low-income adults.', 'Toronto residents 20-64 with low income', '311', 'https://www.toronto.ca/community-people/employment-social-support/support-for-people-in-financial-need/assistance-through-ontario-works/transit-discount/', 'ttc transit bus subway fare presto travel transportation afford'),
('Ontario Electricity Support Program', 'Utilities', 'Monthly credit on your electricity bill if you have low income.', 'Low-income Ontario households', '1-855-831-8151', 'https://ontarioelectricitysupport.ca', 'hydro electricity bill utilities power disconnected energy'),
('Toronto Public Library', 'Internet & learning', 'Free computers, Wi-Fi, printing, Wi-Fi hotspot lending, and newcomer and tutoring programs.', 'Anyone (free library card for Toronto residents)', '416-393-7131', 'https://www.tpl.ca', 'internet wifi computer print laptop study library homework online'),
('Settlement.Org (newcomer services)', 'Newcomers', 'Find free settlement services: language classes, job help, housing and legal info for newcomers.', 'Immigrants and refugees in Ontario', '211', 'https://settlement.org', 'newcomer immigrant refugee english language visa new canada pr'),
('Toronto Seniors Helpline', 'Seniors', 'One number for seniors and caregivers to reach home care, crisis support and community services.', 'Seniors and their caregivers', '416-217-2077', 'https://torontoseniorshelpline.ca', 'senior elderly old parent grandparent caregiver home care aging');

insert into steps (resource_id, step_no, instruction)
select r.id, s.step_no, s.instruction from resources r
join (values
 ('211 Toronto',1,'Dial 2-1-1 from any phone, or text 21166, or use live chat on 211central.ca.'),
 ('211 Toronto',2,'Briefly describe your situation and your neighbourhood or postal code.'),
 ('211 Toronto',3,'Write down the names and numbers of the services they suggest.'),
 ('Daily Bread Food Bank',1,'Go to dailybread.ca/need-food and enter your postal code.'),
 ('Daily Bread Food Bank',2,'Pick the closest food bank and check its open hours.'),
 ('Daily Bread Food Bank',3,'Bring ID and proof of address if you have them (you will not be turned away without them).'),
 ('Toronto Shelter Central Intake',1,'Call 416-338-4766 (or 1-877-338-3398), open 24/7.'),
 ('Toronto Shelter Central Intake',2,'Tell them where you are and who is with you (kids, partner, pets).'),
 ('Toronto Shelter Central Intake',3,'Go to the shelter they assign; ask about transit tokens if you cannot get there.'),
 ('Toronto Rent Bank',1,'Call 311 or apply online through the Toronto Rent Bank page.'),
 ('Toronto Rent Bank',2,'Have your lease, the arrears notice from your landlord, and proof of income ready.'),
 ('Toronto Rent Bank',3,'A worker will contact you to review your application.'),
 ('Federation of Metro Tenants'' Associations Tenant Hotline',1,'Call 416-921-9494 on weekdays.'),
 ('Federation of Metro Tenants'' Associations Tenant Hotline',2,'Have any notice from your landlord (like an N4 or N12) in front of you.'),
 ('Federation of Metro Tenants'' Associations Tenant Hotline',3,'Do not move out before getting advice: a notice is not an eviction order.'),
 ('Ontario Works',1,'Apply online at ontario.ca/page/apply-ontario-works (about 30-45 minutes), or call 416-338-8888.'),
 ('Ontario Works',2,'Have ID, your SIN, bank info, and details of rent and income ready.'),
 ('Ontario Works',3,'A caseworker will call you to finish the application.'),
 ('Employment Ontario',1,'Call 1-800-387-5656 or search "Employment Ontario" on ontario.ca to find a centre near you.'),
 ('Employment Ontario',2,'Book a free appointment with an employment counsellor.'),
 ('Employment Ontario',3,'Bring your resume (or work history) to get help with job search and training funding.'),
 ('Legal Aid Ontario',1,'Call 1-800-668-8258 (free) Monday to Friday.'),
 ('Legal Aid Ontario',2,'Explain your legal problem and any court dates.'),
 ('Legal Aid Ontario',3,'Have proof of income ready; they will check eligibility and refer you to a lawyer or clinic.'),
 ('9-8-8 Suicide Crisis Helpline',1,'Call or text 9-8-8, any time, day or night.'),
 ('9-8-8 Suicide Crisis Helpline',2,'You can talk about anything; you do not need to be in immediate danger.'),
 ('9-8-8 Suicide Crisis Helpline',3,'If you are in immediate danger, call 9-1-1.'),
 ('Gerstein Crisis Centre',1,'Call 416-929-5200, open 24/7.'),
 ('Gerstein Crisis Centre',2,'Talk with a crisis worker about what you are going through.'),
 ('Gerstein Crisis Centre',3,'Ask about mobile crisis visits or a short stay if you need more support.'),
 ('Kids Help Phone',1,'Call 1-800-668-6868 or text CONNECT to 686868.'),
 ('Kids Help Phone',2,'Share as much or as little as you want; it is anonymous.'),
 ('Kids Help Phone',3,'Ask the counsellor for local services if you want ongoing help.'),
 ('Assaulted Women''s Helpline',1,'Call 416-863-0511 (or 1-866-863-0511), 24/7, from a safe phone.'),
 ('Assaulted Women''s Helpline',2,'A counsellor will help you make a safety plan.'),
 ('Assaulted Women''s Helpline',3,'Ask for a shelter referral if you need to leave. In immediate danger, call 9-1-1.'),
 ('Health811',1,'Dial 8-1-1 or chat online at health811.ontario.ca.'),
 ('Health811',2,'Describe your symptoms to the nurse.'),
 ('Health811',3,'Follow their advice on where to go, or ask to be connected to a family doctor through Health Care Connect.'),
 ('Toronto Fair Pass',1,'Check eligibility on the City of Toronto Fair Pass page or call 311.'),
 ('Toronto Fair Pass',2,'Apply online with your income information.'),
 ('Toronto Fair Pass',3,'Once approved, load the discount onto your PRESTO card.'),
 ('Ontario Electricity Support Program',1,'Go to ontarioelectricitysupport.ca and choose Apply.'),
 ('Ontario Electricity Support Program',2,'Enter your electricity account number and household income.'),
 ('Ontario Electricity Support Program',3,'The credit appears on your bill once approved.'),
 ('Toronto Public Library',1,'Visit any branch (find one on tpl.ca) and ask for a free library card with ID and proof of address.'),
 ('Toronto Public Library',2,'Book a computer or connect to free Wi-Fi.'),
 ('Toronto Public Library',3,'Ask staff about borrowing a Wi-Fi hotspot or joining free programs.'),
 ('Settlement.Org (newcomer services)',1,'Go to settlement.org and use "Find services near you".'),
 ('Settlement.Org (newcomer services)',2,'Pick a settlement agency close to you and call to book an appointment.'),
 ('Settlement.Org (newcomer services)',3,'Bring your immigration documents to the appointment.'),
 ('Toronto Seniors Helpline',1,'Call 416-217-2077.'),
 ('Toronto Seniors Helpline',2,'Explain what the senior needs (home care, safety, loneliness, crisis).'),
 ('Toronto Seniors Helpline',3,'They will connect you directly to the right service.')
) as s(name, step_no, instruction) on s.name = r.name;

-- ===== Grants (new Supabase projects don't auto-grant the API roles; RLS still applies) =====
grant usage on schema public to anon, authenticated;
grant select on resources, steps to anon, authenticated;
grant insert on searches to anon, authenticated;
grant usage, select on all sequences in schema public to anon, authenticated;
grant execute on all functions in schema public to anon, authenticated;
