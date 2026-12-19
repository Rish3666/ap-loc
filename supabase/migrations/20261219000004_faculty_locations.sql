-- Phase 2: Live faculty location table for student-side Campus Professor Locator PWA.
-- Aligns with public.access_points text conventions (building, floor, room).
-- NOTE: Draft migration only. Do NOT run against production until reviewed and approved.

create table if not exists public.faculty_locations (
  faculty_id text primary key,
  faculty_name text not null check (length(trim(faculty_name)) > 0),
  department text not null default '',
  building text not null check (length(trim(building)) > 0),
  floor text not null check (length(trim(floor)) > 0),
  room text not null check (length(trim(room)) > 0),
  confidence double precision not null default 0.0
    check (confidence >= 0.0 and confidence <= 1.0),
  is_live boolean not null default false,
  updated_at timestamptz not null default now(),
  source_device text
);

create index if not exists idx_faculty_locations_building_floor
  on public.faculty_locations (building, floor);

create index if not exists idx_faculty_locations_updated_at
  on public.faculty_locations (updated_at desc);

create or replace function public.set_faculty_locations_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_faculty_locations_updated_at on public.faculty_locations;
create trigger trg_faculty_locations_updated_at
  before update on public.faculty_locations
  for each row
  execute function public.set_faculty_locations_updated_at();

-- Row Level Security: public read for students; no unauthenticated writes.
alter table public.faculty_locations enable row level security;

drop policy if exists "faculty_locations_public_read" on public.faculty_locations;
create policy "faculty_locations_public_read"
  on public.faculty_locations
  for select
  to anon, authenticated
  using (true);

-- Phase 2b write path:
-- Service role (backend / edge function) can bypass RLS automatically.
-- Restrictive authenticated policy below denies direct client writes until
-- professor auth (e.g. matching auth.uid()::text = faculty_id or a verified
-- faculty role claim) is configured.
drop policy if exists "faculty_locations_service_write" on public.faculty_locations;
create policy "faculty_locations_service_write"
  on public.faculty_locations
  for all
  to service_role
  using (true)
  with check (true);

-- Example Phase 2b policy once Supabase Auth is enabled for faculty accounts:
-- create policy "faculty_locations_owner_upsert"
--   on public.faculty_locations
--   for insert
--   to authenticated
--   with check (auth.uid()::text = faculty_id);
-- create policy "faculty_locations_owner_update"
--   on public.faculty_locations
--   for update
--   to authenticated
--   using (auth.uid()::text = faculty_id)
--   with check (auth.uid()::text = faculty_id);

-- Enable Supabase Realtime postgres_changes streaming (idempotent).
do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'faculty_locations'
  ) then
    alter publication supabase_realtime add table public.faculty_locations;
  end if;
end $$;
