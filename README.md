# QuickSeva

Compare laptop, computer and IT repair shops in Ahmedabad and book a home visit.
Live site: https://quickseva-nu.vercel.app/

## How it is built

| Part | Where |
| --- | --- |
| Web page | One static `index.html`, built by `build.js` and hosted on Vercel |
| Backend | Supabase project `quickseva` in the Smit Patel organization (Mumbai, ref `vrorsicwgfidyeghlmlf`): Postgres, Auth, row-level security and database functions |
| Database schema | `supabase/schema.sql` |

The browser talks to Supabase directly. Every price check and booking step runs in a
database function (`place_order`, `order_action`, `add_part`, `decide_part`, `review_order`
and others), so a changed browser cannot fake a total or skip a step.

## Folders

```
site/core.html        the main page: layout, shops, cart, bookings, shop and admin panels
scripts/features.js   symptom helper, saved shops, confirmations, shop checklist
scripts/phase1.js     applies scripts/phase1.patches: not fixable, no-shows, can't come,
                      waiting for a part, slot limits and visit fees
scripts/lang.js       English, Gujarati and Hindi switcher
scripts/lang.txt      translations, one line each: English|Gujarati|Hindi
supabase/schema.sql   tables, rules, functions, policies and grants (snapshot, 23 Dec 2026)
supabase/migrations/  changes after the snapshot, applied in date order
tests/                browser tests with a fake Supabase
build.js              builds public/index.html and public/favicon.svg
vercel.json           Vercel build settings
```

## Build and test

```
node build.js                      # writes public/index.html
npm install --no-save playwright   # once, for the tests
npx playwright install chromium
node tests/browser.test.js         # every line should start with "ok"
node tests/phase1.test.js
```

Database tests need a local Postgres 16:

```
psql -d test -f tests/sql/prelude.sql -f supabase/schema.sql \
  -f supabase/migrations/20261224_phase1_booking_states.sql -f tests/sql/phase1_test.sql
```

The last line printed should be `ALL PHASE 1 CHECKS PASSED`.

To add a translation, add a line to `scripts/lang.txt`. Words in `{0}` are filled in by the page.

## Deploy

Connect this repo to the `quickseva` project in Vercel (Settings, Git). Every push to `main`
then builds with `node build.js` and goes live. Pull requests get preview links.

## Plan

The system design, flow charts, edge cases and roadmap are in the QuickSeva design doc:
https://claude.ai/artifact/8xe88tj6bqRE7ayQMVRJ69
