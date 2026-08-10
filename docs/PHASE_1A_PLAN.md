# PHASE_1A_PLAN.md

Phase 1A — Foundation

What I committed in this branch:
- db/migrations/0001_init.sql — full DB schema & initial RLS policies (see the file for details and policy rationale)
- docs/PHASE_1A_PLAN.md — this file
- frontend/README.md — frontend setup notes

High-level deliverables for Phase 1A
- Database schema for all core entities (agencies, users, clients, social_profiles, posts, post_targets, media_assets, approvals, post_metrics, profile_metrics, reports, report_sections).
- Row Level Security policies covering agency staff, team members, and client users. Policies favor:
  - Agency staff (role owner|member) have full access within their agency.
  - Client users (role client) can only read resources tied to their client and submit approvals.
  - Edge Functions / server processes should use the Supabase service_role key for writes that must bypass RLS (metrics sync, publishing callbacks).
- Frontend skeleton + README (placeholder) so you can start frontend dev locally.

What I will do next after you review these migrations and branch:
1. Run the migrations in your Supabase project (I can run them if you provide service_role or CI access). Running will create tables and policies.
2. Create the React + Vite + Tailwind + shadcn/ui skeleton and wire the sidebar and settings UI.
3. Implement Auth (magic link) and a small onboarding Edge Function to create the public.users row when a new auth user signs in.

Security notes / operational guidance
- Ensure you create a public.users row for every auth user at sign-up. The RLS policies rely on that row.
- Service-side processes (Edge Functions) MUST use the Supabase service_role key stored in Supabase secrets — do not put it in the frontend.
- If you want me to run the migration in your Supabase project, either invite me as a project maintainer or provide the service_role key through a secure channel.

Validation checklist (what to click after migrations are applied)
1. Sign up via magic link (after auth is wired) — verify a public.users row is created with id = auth.uid().
2. Create an agency row (or confirm one exists) and set yourself as owner.
3. Create a client and verify it appears in the clients list.
4. Attempt to query clients via the SQL editor as a different user (simulating a client account) to ensure RLS blocks access to other clients.

Questions / next steps required from you now
- Provide Supabase project access (invite) or share service_role key if you want me to run migrations.
- Confirm if you want me to push the frontend skeleton in this branch or create a separate PR for that.

