# Community Connections

Type the problem you're facing in plain words ("I lost my job and can't pay rent") and get matched to a free Toronto community resource, with a step-by-step checklist for how to access it, plus one-tap call and website buttons.

Built for Supabase Builder Day Toronto.

## How it uses Supabase
- **Postgres** stores resources and their numbered access steps.
- **Full-text search** (`tsvector` + GIN index, weighted keywords) inside a SQL function, `find_resources`, turns plain English into a ranked match, called from the browser with `supabase.rpc`.
- **Row Level Security**: the public can read resources and steps and can anonymously log searches (to see what people need most), but nothing else.

## Run it (about 5 minutes)
1. Create a free project at https://supabase.com/dashboard.
2. Open **SQL Editor** and run `supabase/setup.sql`, then `supabase/all_updates.sql`.
3. In **Project Settings > API**, copy the Project URL and the anon public key.
4. Copy `.env.example` to `.env` and paste those two values in.
5. Run `npm install` and then `npm run dev`, and open the link it prints.

## Notes
Resource details are a starter set for Toronto. Always confirm with the service, and re-check phone numbers before real-world use.

## Features
- **For me / for someone else** toggle (caregivers, family, friends).
- Plain-English search ranked by Postgres full-text search **plus community ratings** (👍/👎 stored in Supabase).
- Follow-up "What kind of help?" chips (Food, Home care, Housing...) to refine results.
- Step-by-step checklist, one-tap Call and Website buttons for every resource.
- Agency-owned vs community-curated label on each listing.
- Anonymous search log shows what the community needs most.

## Trust & safety
- Every listing has **🚩 Report wrong info**. After 3 flags, a Postgres trigger pulls it from search for moderator review.
- AI-found resources start unverified; humans verify them before they get the "Agency-owned / verified" label.
- Privacy first: searches are anonymous and auto-delete after a set time, unless a user chooses **Keep my results**, which asks them to sign in with Supabase Auth.

## Accessibility
- ♿ button with larger text sizes and high-contrast mode (saved on the device).
- Works in any browser, so people without a smartphone can use a library or public computer.
- Browser auto-translate (e.g. Google Translate) for any language.

## Business model
- Free for people looking for help.
- Agencies pay a monthly subscription to verify and manage their own listings.

## Safety notes
- Health- or legal-sounding questions show a clear notice: **not medical or legal advice**, with Health811 and Legal Aid Ontario linked.
- Set your location once (postal code or browser location, saved only on your device) to see nearby help.

## Less friction
- **✉️ Email them for me:** for agencies that only take email, one tap opens a pre-written intake email with the need and area filled in.
- **✍️ Share the steps that worked for you:** people post the real steps they took; after review they appear as "Steps that worked for others".
- Demo listing "Meals on Wheels (North York community agency)" uses a placeholder email and sample tip; replace with a real agency before launch.

## Your searches, your choice
- Optional sign-in by **magic link** (Supabase Auth, no password). Signed-in users get **My saved searches**; RLS means you can only ever see your own.
- Not signed in? Searches stay anonymous.
- Setup: in Supabase › Authentication › URL Configuration, add your app URL (e.g. `http://localhost:5173`) to Redirect URLs.

## Private or public sharing
- **✅ This worked for me** offers two choices: **🔒 Keep it private** (just a "worked" signal that boosts ranking, with no text) or **🌍 Share publicly, anonymously**.
- Public posts are auto-scrubbed of emails, phone numbers, postal codes and street addresses. You can edit before posting, and posts are never linked to your account. Ratings don't store your search text.

## Community verification & reviews
- **✅ Verified by community** badge on listings the community has confirmed.
- **⭐ Ratings & comments** on every listing: % helpful, thumbs up/down counts, and anonymous comments.
- Demo note: the verified badges, seeded ratings and sample comments are demo data for the hackathon (`tips.is_demo = true`).

## Growth & metrics
- Onboard people for free with Supabase Auth; that user base is what attracts agencies to sign up.
- Agencies see how many people tapped **Call** or **Website** on their listing (`clicks` table, `agency_click_stats` view).
- Volunteer moderators review flagged listings.
- Volunteering searches pull the top 3 roles from Volunteer Toronto.

## How is this different from Google?
Google returns web pages, often sponsored, and you still click through site after site. Community Connections returns the **service itself**, ranked by the community instead of ads, with the exact steps to get it, one-tap calling, and human-verified info. It works for "someone else" (caregivers), in high contrast and large text, on any public computer.

## Two kinds of trust
- **🙌 Community ranking:** "this worked" votes rank listings. This is also how we measure impact: every "this worked" is someone who got help.
- **🏛 Agency verified:** an official badge for agencies that verify and manage their own listing (paid tier). Separate from **✅ Verified by community**.
- **❗ Report:** signed-in users can report a listing or map pin; 3 reports pulls it for admin review.
- **🖨 Save / print this list:** social workers can save results as a PDF to hand to clients.

## SMS line (for people without internet)
`supabase/functions/sms` is a Supabase Edge Function that answers text messages with the top match and its steps.
1. Install the Supabase CLI and run `supabase functions deploy sms --no-verify-jwt` (Twilio can't send a Supabase JWT).
2. Buy a phone number in Twilio (paid) and set its "A message comes in" webhook to `https://<project-ref>.functions.supabase.co/sms` (HTTP POST).
3. Before going live, add Twilio signature verification (see the TODO in the function).

## More features
- **Sign-in to contribute:** rating, comments, reports, claims and new listings need a (free, passwordless) account; one vote per person per listing; max 20 contributions per hour (Postgres trigger).
- **🟢 Open now:** typical hours per listing (Toronto time) with an "Open now" filter. 24/7 lines always show.
- **✅ Eligibility check:** 3 questions (age, income, housing) suggest programs you may qualify for (OAS/GIS, Ontario Works, Fair Pass, OESP, Rent Bank). Nothing is stored.
- **⏰ Remind me:** downloads a calendar reminder (.ics) for tomorrow 10 AM with the phone number and steps.
- **🏛 Agency dashboard:** agencies sign in, claim their listing, and once an admin approves (`update agency_owners set approved = true where id = ...;`) they can edit hours/contact info and see shown-as-best-match, calls, website visits and "this worked" counts.
- **🌐 Languages:** UI in English, Français, Español, 中文, ਪੰਜਾਬੀ, Tagalog (first-pass translations, need native-speaker review). Listings stay in English; browser translate covers them.
- **Demo data:** seeded ratings, badges and comments are labelled as demo in the app.

## Roadmap
- **Phone/SMS line for people without internet:** text your problem to a number and get the top resource + steps back by SMS (Twilio webhook → Supabase Edge Function → `find_resources`).
- Personal profile with qualifiers (age, income, location) to tailor results and auto-fill applications.
- Agencies claim and update their own listings (Supabase Auth + RLS), shown as "Agency-owned info".
- Auto-refresh listings from agency websites; fall back to last known contact.
- AI matching with pgvector embeddings; more cities and languages.
