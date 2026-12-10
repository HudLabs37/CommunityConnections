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
