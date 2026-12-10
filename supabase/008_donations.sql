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
