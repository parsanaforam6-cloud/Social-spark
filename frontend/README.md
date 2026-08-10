# frontend/README.md

Frontend bootstrap (Phase 1A)

This repository will use the stack specified in the spec:
- React + TypeScript + Vite
- Tailwind CSS
- shadcn/ui (components)

Local setup (dev machine)
1. Node.js 18+ installed
2. Copy .env.example to .env and fill in these environment variables (will be created during Phase 1A):
   - VITE_SUPABASE_URL=
   - VITE_SUPABASE_ANON_KEY=
   - NEXT_PUBLIC_SUPABASE_URL (if using deploys that expect this)
   - NEXT_PUBLIC_SUPABASE_ANON_KEY

Running locally
- Install dependencies: npm install
- Start dev server: npm run dev

Notes for developers
- Do not store service_role keys or any provider API keys in the frontend. Use Supabase Edge Functions and Supabase Secrets for server-side operations.
- RLS is enforced from day one. Ensure the current user exists in the public.users table (id = auth.uid()). Use an auth hook/Edge Function to create the user record on first sign-in.

