# Quick Market — safe launch plan

## Audit result (2026-12-10)

The connected GitHub repository `nikolairuchko-ops/QuickMarket` exists, is writable, and has default branch `main`, but GitHub reports repository size 0 and the Contents API reports: "This repository is empty." There is no application source or deploy configuration to audit. The bootstrap files in this repository are new scaffolding, not a review of an existing app.

No Quick Market Supabase project exists in the connected account. A separate project creation was attempted in the selected organization, but Supabase rejected it because the account has reached the maximum of two active free projects. The existing Coach Link and Rover Market projects were left untouched.

## Phase 1 — unblock infrastructure

1. Decide whether to upgrade the Supabase organization plan or pause/delete an existing project. Do not pause or delete Coach Link or Rover Market without an explicit instruction.
2. Create a dedicated Supabase project named Quick Market in the EU region (Frankfurt / `eu-central-1` is the proposed region).
3. Configure Auth site URL and redirects for `https://quickmarket.app` and the selected preview domain.
4. Enable email confirmation and CAPTCHA/rate limits before public sign-up.
5. Create publishable and secret API keys. Put only the publishable key in the browser. Store secret keys only in Supabase Edge Function secrets.

## Phase 2 — database and API

1. Install the current Supabase CLI and run `supabase --help`.
2. Generate the migration filename with `supabase migration new marketplace_core`.
3. Review and move the SQL from `supabase/schema.sql` into that generated migration.
4. Run the migration against a local/disposable database, then run RLS tests for anon, customer A, customer B, and developer A.
5. Run Supabase security advisors. Fix all errors and review warnings before applying to production.
6. Deploy `create-order` only after the migration is applied and its RPC is verified.
7. Add a payment-provider-specific checkout function and webhook only after selecting the provider. Verify webhook signatures against the raw request body, enforce idempotency using provider event IDs, and update order/payment/license state in a single transaction. Never issue a license based on a browser redirect.

## Phase 3 — Cloudflare Pages

1. Connect the GitHub repository to Cloudflare Pages after the actual frontend is added.
2. Set the build command and output directory only after detecting the framework/build artifacts; none exist in the empty repository today.
3. Add browser variables: `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` (public key by design). Never add a Supabase secret key or Cloudflare API token to Pages variables exposed to browser builds.
4. Configure production domain `quickmarket.app`, HTTPS, preview deployments, and security headers.
5. Test the preview deployment before attaching production traffic.

## Phase 4 — launch gates

- Anonymous users can read only active categories and published products.
- A customer can read only their own profile, orders, payments, and licenses.
- A developer can edit only their own draft products; publishing is moderator/admin-controlled in the next iteration.
- Browser clients cannot write payment, license, or audit records.
- Order price and totals are calculated from database product prices, never trusted from the browser.
- Payment webhook signature and duplicate-event tests pass.
- Secret scanning, dependency audit, and RLS tests pass.
- Backups, monitoring, error reporting, and rollback procedure are documented.

## Current blocker

The Supabase free-project quota prevents creating the dedicated project. No database or Edge Function has been deployed. The SQL and function are prepared as a starting point only and must be tested in the dedicated project before production.
