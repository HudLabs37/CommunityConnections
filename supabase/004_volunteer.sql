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
