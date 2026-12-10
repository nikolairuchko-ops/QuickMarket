# Quick Market

Quick Market is a digital marketplace for business tools, templates, and extensions.

## Current state

This repository was empty when the infrastructure audit was performed. There was no application source, package manifest, Cloudflare Pages configuration, Supabase project configuration, or existing migration history to audit.

The files in this bootstrap are a **reviewable starting point**, not a production deployment:
- `supabase/schema.sql` — initial marketplace schema proposal with RLS.
- `supabase/functions/create-order/` — authenticated order-creation endpoint.
- `supabase/config.toml` — local Supabase function configuration.
- `docs/DEPLOYMENT.md` — staged deployment checklist.

The schema must be converted into a CLI-generated migration and tested against a disposable/local database before production use. Payment-provider integration and license issuance are intentionally not enabled until the provider and its webhook contract are selected.

## Product MVP

1. Public catalog: published products and categories.
2. Customer identity and account.
3. Order creation with server/database-calculated price.
4. Payment confirmation through a verified provider webhook.
5. License/access issuance only after verified payment.
6. Developer cabinet and product management.

## Local setup

Install the current Supabase CLI and follow its official help output. Create a migration using `supabase migration new marketplace_core`, move the reviewed SQL from `supabase/schema.sql` into that generated migration, then run local reset/tests before linking a remote project.

Do not commit Supabase secret keys, Cloudflare API tokens, payment secrets, or customer data. Browser code may contain only the Supabase publishable key.
