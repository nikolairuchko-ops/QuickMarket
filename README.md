# Quick Market

Quick Market is a marketplace for ready-made business applications, templates, modules, and extensions.

## Current repository state

The repository contains a mobile-first static HTML prototype and the first deployment/backend scaffolding.

- `index.html` — Cloudflare Pages entry point; marketplace catalog, template details, visual builder, and project list.
- `quick_market_marketplace.html` — synchronized standalone copy of the prototype for direct preview.
- `manifest.webmanifest`, `sw.js`, `icon.svg` — installable-app metadata and a lightweight offline shell.
- `_headers` — baseline static-site security headers for Cloudflare Pages.
- `supabase/schema.sql` — initial marketplace database proposal with row-level security.
- `supabase/functions/create-order/` — authenticated order-creation endpoint proposal.
- `docs/DEPLOYMENT.md` — deployment and release checklist.
- `scripts/validate.mjs` — dependency-free static validation.

## What works in the current frontend

- Eight sample business templates, search, category filters, and template detail sheets.
- Visual preview with editable app name, description, color, currency, and template.
- Local project save, edit, and delete using browser `localStorage`.
- PWA manifest and service-worker cache for the app shell.

Local projects are stored only in the current browser/device. They are not cloud-synced and can be lost if browser site data is cleared. The current product catalog and prices are demo data.

## What is not live yet

There is no production authentication, remote database connection, payment checkout, payment webhook, license issuance, developer moderation workflow, or generated/published customer app. The preview is not a deployable app package. Do not advertise these capabilities as available until implemented and tested.

## Local preview

Open `index.html` through a local static server (recommended) or deploy the repository as a static Cloudflare Pages site with:

- Build command: none
- Build output directory: `.` (repository root)
- Production entry point: `index.html`

Service workers require HTTPS or localhost. For local testing, use any simple static HTTP server.

## Validation

Run:

```bash
npm test
```

No build step or third-party package installation is required.

## Backend and security

The SQL and Edge Function are scaffolding, not a production backend. Before deploying them:

1. Create a dedicated Quick Market Supabase project.
2. Generate a timestamped migration with the Supabase CLI and test it locally.
3. Run RLS tests for anonymous users, two separate customers, and two developers.
4. Review Supabase security advisors and test order creation under authenticated JWTs.
5. Add provider-specific checkout and a verified, idempotent webhook before accepting payments.
6. Issue licenses only after a verified payment event.

Never put Supabase secret/service-role keys, payment secrets, or Cloudflare API tokens in browser code. Only a publishable Supabase key may be exposed to the browser.
