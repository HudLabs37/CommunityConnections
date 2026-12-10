-- Reports require sign-in; demo "Agency verified" listings.
drop policy if exists "public insert flags" on flags;
drop policy if exists "signed-in insert flags" on flags;
create policy "signed-in insert flags" on flags for insert to authenticated with check (true);
revoke insert on flags from anon;
grant insert on flags to authenticated;
update resources set agency_owned = true where name in ('211 Toronto', 'Ontario Health atHome (home care)', 'Volunteer Toronto');
