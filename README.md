# Find Help Toronto

Type the problem you're facing in plain words ("I lost my job and can't pay rent") and get matched to a free Toronto community resource, with a step-by-step checklist for how to access it, plus one-tap call and website buttons.

Built for Supabase Builder Day Toronto.

## How it uses Supabase
- **Postgres** stores resources and their numbered access steps.
- **Full-text search** (`tsvector` + GIN index, weighted keywords) inside a SQL function, `find_resources`, turns plain English into a ranked match, called from the browser with `supabase.rpc`.
- **Row Level Security**: the public can read resources and steps and can anonymously log searches (to see what people need most), but nothing else.

## Run it (about 5 minutes)
1. Create a free project at https://supabase.com/dashboard.
2. Open **SQL Editor**, paste all of `supabase/setup.sql`, and click **Run**.
3. In **Project Settings > API**, copy the Project URL and the anon public key.
4. Copy `.env.example` to `.env` and paste those two values in.
5. Run `npm install` and then `npm run dev`, and open the link it prints.

## Notes
Resource details are a starter set for Toronto. Always confirm with the service, and re-check phone numbers before real-world use.
