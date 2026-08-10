-- 0001_init.sql
-- Initial schema and RLS policies for Social-spark
-- Generated: Phase 1A

-- Enable extensions
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- TABLE: agencies
CREATE TABLE IF NOT EXISTS public.agencies (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  logo_url text,
  brand_primary_color text,
  brand_secondary_color text,
  created_at timestamptz DEFAULT now()
);

-- TABLE: users
-- NOTE: users.id is intended to mirror auth.users(id) (supabase auth) and should be set to auth.uid() on sign-up.
CREATE TABLE IF NOT EXISTS public.users (
  id uuid PRIMARY KEY,
  agency_id uuid REFERENCES public.agencies(id) ON DELETE CASCADE,
  client_id uuid NULL,
  email text NOT NULL,
  full_name text,
  role text NOT NULL CHECK (role IN ('owner','member','client')),
  avatar_url text,
  created_at timestamptz DEFAULT now()
);

-- TABLE: clients
CREATE TABLE IF NOT EXISTS public.clients (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  agency_id uuid NOT NULL REFERENCES public.agencies(id) ON DELETE CASCADE,
  name text NOT NULL,
  logo_url text,
  brand_color text,
  industry text,
  report_recipient_emails text[] DEFAULT '{}',
  status text DEFAULT 'active',
  created_at timestamptz DEFAULT now()
);

-- TABLE: social_profiles
CREATE TABLE IF NOT EXISTS public.social_profiles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  platform text NOT NULL,
  platform_account_id text,
  handle text,
  display_name text,
  profile_picture_url text,
  provider_profile_key text,
  connected_at timestamptz,
  status text DEFAULT 'connected'
);

-- TABLE: posts
CREATE TABLE IF NOT EXISTS public.posts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  created_by uuid REFERENCES public.users(id),
  status text NOT NULL DEFAULT 'draft', -- draft|pending_approval|approved|rejected|scheduled|published|failed
  base_caption text,
  scheduled_at timestamptz,
  published_at timestamptz,
  provider_post_id text,
  requires_manual_music boolean DEFAULT false,
  notes text,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- TABLE: post_targets
CREATE TABLE IF NOT EXISTS public.post_targets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  social_profile_id uuid NOT NULL REFERENCES public.social_profiles(id) ON DELETE CASCADE,
  platform text NOT NULL,
  caption_override text,
  first_comment text,
  platform_options jsonb DEFAULT '{}'::jsonb,
  status text DEFAULT 'pending',
  provider_post_id text,
  permalink text,
  error_message text
);

-- TABLE: media_assets
CREATE TABLE IF NOT EXISTS public.media_assets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid REFERENCES public.posts(id) ON DELETE CASCADE,
  storage_path text,
  media_type text CHECK (media_type IN ('image','video')),
  width int,
  height int,
  duration_sec int,
  sort_order int DEFAULT 0,
  thumbnail_url text
);

-- TABLE: approvals
CREATE TABLE IF NOT EXISTS public.approvals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  client_user_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  decision text NOT NULL CHECK (decision IN ('approved','rejected','changes_requested')),
  comment text,
  created_at timestamptz DEFAULT now()
);

-- TABLE: post_metrics
CREATE TABLE IF NOT EXISTS public.post_metrics (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_target_id uuid NOT NULL REFERENCES public.post_targets(id) ON DELETE CASCADE,
  captured_at timestamptz DEFAULT now(),
  impressions bigint,
  reach bigint,
  likes bigint,
  comments bigint,
  shares bigint,
  saves bigint,
  video_views bigint,
  watch_time_sec double precision,
  clicks bigint,
  engagement_rate double precision,
  raw_json jsonb
);

-- TABLE: profile_metrics
CREATE TABLE IF NOT EXISTS public.profile_metrics (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  social_profile_id uuid NOT NULL REFERENCES public.social_profiles(id) ON DELETE CASCADE,
  metric_date date NOT NULL,
  followers bigint,
  follower_change bigint,
  impressions bigint,
  reach bigint,
  profile_views bigint,
  website_clicks bigint,
  raw_json jsonb
);

-- TABLE: reports
CREATE TABLE IF NOT EXISTS public.reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  period_start date NOT NULL,
  period_end date NOT NULL,
  status text DEFAULT 'draft', -- draft|finalized|sent
  pdf_url text,
  pptx_url text,
  generated_at timestamptz,
  config_json jsonb DEFAULT '{}'::jsonb
);

-- TABLE: report_sections
CREATE TABLE IF NOT EXISTS public.report_sections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  report_id uuid NOT NULL REFERENCES public.reports(id) ON DELETE CASCADE,
  section_type text NOT NULL,
  sort_order int DEFAULT 0,
  content_json jsonb
);

-- Indexes for common queries
CREATE INDEX IF NOT EXISTS idx_posts_client_id ON public.posts(client_id);
CREATE INDEX IF NOT EXISTS idx_social_profiles_client_id ON public.social_profiles(client_id);
CREATE INDEX IF NOT EXISTS idx_post_targets_post_id ON public.post_targets(post_id);
CREATE INDEX IF NOT EXISTS idx_profile_metrics_profile_date ON public.profile_metrics(social_profile_id, metric_date);
CREATE INDEX IF NOT EXISTS idx_post_metrics_target_captured ON public.post_metrics(post_target_id, captured_at);

-- ROW LEVEL SECURITY POLICIES
-- Note: This policy set assumes the public.users table mirrors auth.users(id) and that users.id = auth.uid().

-- Enable RLS on all tenant-aware tables
ALTER TABLE public.agencies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.social_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.post_targets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.media_assets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.approvals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.post_metrics ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profile_metrics ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.report_sections ENABLE ROW LEVEL SECURITY;

-- Helper function: check if current auth user is an agency team member (owner|member)
CREATE OR REPLACE FUNCTION public.is_agency_member(a_id uuid) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT EXISTS (SELECT 1 FROM public.users u WHERE u.id = auth.uid()::uuid AND u.agency_id = a_id AND u.role IN ('owner','member'));
$$;

-- Helper function: check if current auth user is the client user for a client_id
CREATE OR REPLACE FUNCTION public.is_client_user(c_id uuid) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT EXISTS (SELECT 1 FROM public.users u WHERE u.id = auth.uid()::uuid AND u.client_id = c_id AND u.role = 'client');
$$;

-- agencies: only agency members can select/update; creation restricted to service role or owner flow handled server-side
CREATE POLICY "agencies_select_for_agency_members" ON public.agencies FOR SELECT USING (public.is_agency_member(agencies.id));
CREATE POLICY "agencies_update_for_agency_members" ON public.agencies FOR UPDATE USING (public.is_agency_member(agencies.id));

-- users: users can see their own user row; agency members can see users in their agency; client users can see themselves
CREATE POLICY "users_select_self_or_agency" ON public.users FOR SELECT USING (
  auth.uid()::uuid = users.id
  OR public.is_agency_member(users.agency_id)
  OR (users.client_id IS NOT NULL AND public.is_client_user(users.client_id))
);
CREATE POLICY "users_update_self" ON public.users FOR UPDATE USING (auth.uid()::uuid = users.id);
CREATE POLICY "users_insert_agency_member" ON public.users FOR INSERT WITH CHECK (public.is_agency_member(NEW.agency_id));

-- clients: agency members can create/update/delete/select; client users can select their own client row
CREATE POLICY "clients_select_for_agency_or_client" ON public.clients FOR SELECT USING (
  public.is_agency_member(clients.agency_id) OR public.is_client_user(clients.id)
);
CREATE POLICY "clients_insert_for_agency_members" ON public.clients FOR INSERT WITH CHECK (public.is_agency_member(NEW.agency_id));
CREATE POLICY "clients_update_for_agency_members" ON public.clients FOR UPDATE USING (public.is_agency_member(clients.agency_id));
CREATE POLICY "clients_delete_for_agency_members" ON public.clients FOR DELETE USING (public.is_agency_member(clients.agency_id));

-- social_profiles: agency members and client users (for their client) can select; only agency members can insert/update/delete
CREATE POLICY "social_profiles_select" ON public.social_profiles FOR SELECT USING (
  public.is_agency_member(social_profiles.client_id) OR public.is_client_user(social_profiles.client_id)
);
CREATE POLICY "social_profiles_write" ON public.social_profiles FOR INSERT, UPDATE, DELETE USING (public.is_agency_member(social_profiles.client_id));

-- posts: agency members can create/update/delete/select for their clients; client users can select posts for their client and create approvals only (handled below)
CREATE POLICY "posts_select" ON public.posts FOR SELECT USING (
  public.is_agency_member(posts.client_id) OR public.is_client_user(posts.client_id)
);
CREATE POLICY "posts_insert_agency" ON public.posts FOR INSERT WITH CHECK (public.is_agency_member(NEW.client_id));
CREATE POLICY "posts_update_agency" ON public.posts FOR UPDATE USING (public.is_agency_member(posts.client_id));
CREATE POLICY "posts_delete_agency" ON public.posts FOR DELETE USING (public.is_agency_member(posts.client_id));

-- post_targets: same tenant rules as posts
CREATE POLICY "post_targets_select" ON public.post_targets FOR SELECT USING (
  -- join to posts to check client ownership
  EXISTS (SELECT 1 FROM public.posts p WHERE p.id = post_targets.post_id AND (public.is_agency_member(p.client_id) OR public.is_client_user(p.client_id)))
);
CREATE POLICY "post_targets_write" ON public.post_targets FOR INSERT, UPDATE, DELETE USING (
  EXISTS (SELECT 1 FROM public.posts p WHERE p.id = post_targets.post_id AND public.is_agency_member(p.client_id))
);

-- media_assets: follow post's client
CREATE POLICY "media_assets_select" ON public.media_assets FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.posts p WHERE p.id = media_assets.post_id AND (public.is_agency_member(p.client_id) OR public.is_client_user(p.client_id)))
);
CREATE POLICY "media_assets_write" ON public.media_assets FOR INSERT, UPDATE, DELETE USING (
  EXISTS (SELECT 1 FROM public.posts p WHERE p.id = media_assets.post_id AND public.is_agency_member(p.client_id))
);

-- approvals: clients must be able to insert approvals for posts belonging to their client; agency members can view approval history
CREATE POLICY "approvals_insert_client" ON public.approvals FOR INSERT WITH CHECK (
  auth.uid()::uuid = NEW.client_user_id
  AND EXISTS (SELECT 1 FROM public.posts p WHERE p.id = NEW.post_id AND p.client_id = (SELECT client_id FROM public.users WHERE id = auth.uid()::uuid))
);
CREATE POLICY "approvals_select_agency_or_client" ON public.approvals FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.posts p WHERE p.id = approvals.post_id AND public.is_agency_member(p.client_id))
  OR EXISTS (SELECT 1 FROM public.posts p WHERE p.id = approvals.post_id AND public.is_client_user(p.client_id))
);
CREATE POLICY "approvals_update_agency" ON public.approvals FOR UPDATE USING (public.is_agency_member((SELECT p.client_id FROM public.posts p WHERE p.id = approvals.post_id)));

-- post_metrics and profile_metrics: readable by agency members and client users for their client
CREATE POLICY "post_metrics_select" ON public.post_metrics FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.post_targets pt JOIN public.posts p ON p.id = pt.post_id WHERE pt.id = post_metrics.post_target_id AND (public.is_agency_member(p.client_id) OR public.is_client_user(p.client_id)))
);
CREATE POLICY "post_metrics_insert" ON public.post_metrics FOR INSERT WITH CHECK (true); -- writes will be done server-side (edge functions) using service role

CREATE POLICY "profile_metrics_select" ON public.profile_metrics FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.social_profiles sp WHERE sp.id = profile_metrics.social_profile_id AND (public.is_agency_member(sp.client_id) OR public.is_client_user(sp.client_id)))
);
CREATE POLICY "profile_metrics_insert" ON public.profile_metrics FOR INSERT WITH CHECK (true); -- server-side writes

-- reports and report_sections: agency members should be able to create/edit; clients can view their client's reports
CREATE POLICY "reports_select" ON public.reports FOR SELECT USING (
  public.is_agency_member(reports.client_id) OR public.is_client_user(reports.client_id)
);
CREATE POLICY "reports_write_agency" ON public.reports FOR INSERT, UPDATE, DELETE USING (public.is_agency_member(reports.client_id)) WITH CHECK (public.is_agency_member(reports.client_id));

CREATE POLICY "report_sections_select" ON public.report_sections FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.reports r WHERE r.id = report_sections.report_id AND (public.is_agency_member(r.client_id) OR public.is_client_user(r.client_id)))
);
CREATE POLICY "report_sections_write" ON public.report_sections FOR INSERT, UPDATE, DELETE USING (
  EXISTS (SELECT 1 FROM public.reports r WHERE r.id = report_sections.report_id AND public.is_agency_member(r.client_id))
) WITH CHECK (
  EXISTS (SELECT 1 FROM public.reports r WHERE r.id = report_sections.report_id AND public.is_agency_member(r.client_id))
);

-- Notes:
-- 1) Edge Functions / server-side processes should use the supabase service_role key and run as an elevated role for inserts/updates where RLS would block (e.g., metrics sync). RLS will not apply to service_role operations.
-- 2) The application must ensure users.id matches auth.uid() when creating user rows (create users row on first sign-in via an Edge Function/session hook).
-- 3) The helper functions public.is_agency_member and public.is_client_user rely on public.users rows being correct and present for every authenticated user.

-- End of migration
