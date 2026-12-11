# Quick Market — deployment and release checklist

## Repository and frontend

The repository now contains a static mobile-first prototype. The production entry point is `index.html` in the repository root. The original `quick_market_marketplace.html` is kept as a synchronized standalone preview.

### Cloudflare Pages settings

For a static deployment:

- Framework preset: None
- Build command: leave empty
- Build output directory: `.` (repository root)
- Root directory: `/`
- Production branch: `main`

After connecting the repository, deploy a preview first. Verify that `https://<preview-host>/` returns the application, `/manifest.webmanifest` and `/sw.js` are served, and the browser console has no runtime errors. Only then attach `quickmarket.app`.

The repository includes a `_headers` file with baseline security headers. Revisit the policy when external scripts, payments, analytics, or embeds are introduced. Do not weaken browser protections without a specific requirement.

## Current frontend capability boundary

Working in the static prototype:
- Demo catalog of eight templates, search, categories, details.
- Visual builder and local preview.
- Local project create/edit/delete stored in browser `localStorage`.
- Installable-app metadata and a basic offline shell cache.

Not implemented:
- Real user accounts or cloud sync.
- Live products/catalog management.
- Generated customer application packages or customer publishing.
- Checkout, provider callbacks/webhooks, refunds, or license issuance.
- Developer verification, moderation, or admin roles.

Local project data is device/browser-specific and can be erased with browser storage. Do not treat it as backup or account storage.

## Supabase — blocked pending project availability

A dedicated Quick Market Supabase project has not been created. The connected organization previously reached its two-active-free-project quota. Existing Coach Link and Rover Market projects were intentionally left untouched. Do not pause/delete them without explicit user approval; do not upgrade to a paid plan without presenting the cost and obtaining approval.

When a dedicated project is available:

1. Create a timestamped migration using `supabase migration new marketplace_core`.
2. Move reviewed SQL from `supabase/schema.sql` into the generated migration.
3. Test migration locally before applying remotely.
4. Run RLS tests as anon, customer A, customer B, developer A, and developer B.
5. Confirm developers can insert/update only their own drafts and cannot publish or edit another developer's products.
6. Confirm customers can read only their own orders, order items, payments, and licenses.
7. Confirm browser roles cannot write payment, license, or audit records.
8. Run Supabase security advisors and inspect all errors/warnings.
9. Deploy the Edge Function only after the SQL/RPC has been tested with real authenticated JWTs.

The schema is still an initial proposal. It is not a production migration and has not been applied or integration-tested.

## Payments and licenses

Select the payment provider before implementing checkout. The provider integration must:
- Create checkout sessions server-side from database-calculated prices.
- Verify webhook signatures using the raw request body.
- Enforce idempotency using provider event IDs.
- Transition payment/order state transactionally.
- Issue licenses only after a verified successful payment event.
- Support failed, cancelled, refunded, and duplicate webhook events.

Never trust a browser redirect as proof of payment.

## Release gates

- `npm test` passes.
- Preview URL works on mobile and desktop.
- HTTPS and custom domain are verified.
- No secrets appear in client bundles or repository history.
- Auth, RLS, checkout, webhook, and license tests pass before any paid launch.
- Monitoring, backups, and rollback are documented.
