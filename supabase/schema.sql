-- BreakThyme Crew Flow schema. Run once in Supabase SQL Editor.
-- Uses authenticated user IDs and row-level security. Never disable RLS for these tables.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Crew member',
  role text not null default 'crew' check (role in ('crew','admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.jobs (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null references auth.users(id),
  title text not null,
  venue text not null,
  event_date date not null,
  start_time time not null,
  end_time time not null,
  pay numeric(10,2) not null default 0 check (pay >= 0),
  required_crew integer not null default 1 check (required_crew > 0),
  positions text[] not null default '{}',
  description text not null default '',
  status text not null default 'open' check (status in ('open','full','ongoing','completed','cancelled')),
  published boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.applications (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null references public.jobs(id) on delete cascade,
  crew_id uuid not null references public.profiles(id) on delete cascade,
  position text,
  status text not null default 'pending' check (status in ('pending','approved','rejected','withdrawn')),
  applied_at timestamptz not null default now(),
  reviewed_at timestamptz,
  unique(job_id, crew_id)
);

create table if not exists public.attendance (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null references public.jobs(id) on delete cascade,
  crew_id uuid not null references public.profiles(id) on delete cascade,
  attendance_status text not null default 'present' check (attendance_status in ('present','absent','late','excused')),
  clock_in timestamptz,
  clock_out timestamptz,
  working_hours numeric(7,2) check (working_hours >= 0),
  notes text not null default '',
  updated_at timestamptz not null default now(),
  unique(job_id, crew_id)
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null references public.jobs(id) on delete cascade,
  crew_id uuid not null references public.profiles(id) on delete cascade,
  amount numeric(10,2) not null default 0 check (amount >= 0),
  payment_status text not null default 'pending' check (payment_status in ('pending','paid')),
  paid_at timestamptz,
  notes text not null default '',
  updated_at timestamptz not null default now(),
  unique(job_id, crew_id)
);

-- Automatically create crew profiles at signup; accounts are not admins by default.
create or replace function public.create_crew_profile()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles(id, display_name)
  values (new.id, coalesce(nullif(new.raw_user_meta_data->>'display_name',''), split_part(new.email,'@',1), 'Crew member'))
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created_breakthyme on auth.users;
create trigger on_auth_user_created_breakthyme after insert on auth.users
for each row execute procedure public.create_crew_profile();

-- Security-definer helper avoids recursive profile RLS policies.
create or replace function public.is_breakthyme_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin');
$$;
revoke all on function public.is_breakthyme_admin() from public;
grant execute on function public.is_breakthyme_admin() to authenticated;

alter table public.profiles enable row level security;
alter table public.jobs enable row level security;
alter table public.applications enable row level security;
alter table public.attendance enable row level security;
alter table public.payments enable row level security;

drop policy if exists "profiles read self or admin" on public.profiles;
create policy "profiles read self or admin" on public.profiles for select to authenticated using (id = (select auth.uid()) or public.is_breakthyme_admin());
-- No client role-update policy. Promote trusted admins through SQL Editor only.

drop policy if exists "published jobs or admin read" on public.jobs;
create policy "published jobs or admin read" on public.jobs for select to authenticated using (published or public.is_breakthyme_admin());
drop policy if exists "admin inserts jobs" on public.jobs;
create policy "admin inserts jobs" on public.jobs for insert to authenticated with check (public.is_breakthyme_admin() and created_by = (select auth.uid()));
drop policy if exists "admin updates jobs" on public.jobs;
create policy "admin updates jobs" on public.jobs for update to authenticated using (public.is_breakthyme_admin()) with check (public.is_breakthyme_admin());
drop policy if exists "admin deletes jobs" on public.jobs;
create policy "admin deletes jobs" on public.jobs for delete to authenticated using (public.is_breakthyme_admin());

drop policy if exists "applications read own or admin" on public.applications;
create policy "applications read own or admin" on public.applications for select to authenticated using (crew_id = (select auth.uid()) or public.is_breakthyme_admin());
drop policy if exists "crew applies to published jobs" on public.applications;
create policy "crew applies to published jobs" on public.applications for insert to authenticated with check (crew_id = (select auth.uid()) and status = 'pending' and exists (select 1 from public.jobs j where j.id = job_id and j.published and j.status = 'open'));
drop policy if exists "admin reviews applications" on public.applications;
create policy "admin reviews applications" on public.applications for update to authenticated using (public.is_breakthyme_admin()) with check (public.is_breakthyme_admin());
drop policy if exists "admin deletes applications" on public.applications;
create policy "admin deletes applications" on public.applications for delete to authenticated using (public.is_breakthyme_admin());

drop policy if exists "attendance read own or admin" on public.attendance;
create policy "attendance read own or admin" on public.attendance for select to authenticated using (crew_id = (select auth.uid()) or public.is_breakthyme_admin());
drop policy if exists "admin manages attendance" on public.attendance;
create policy "admin manages attendance" on public.attendance for all to authenticated using (public.is_breakthyme_admin()) with check (public.is_breakthyme_admin());

drop policy if exists "payments read own or admin" on public.payments;
create policy "payments read own or admin" on public.payments for select to authenticated using (crew_id = (select auth.uid()) or public.is_breakthyme_admin());
drop policy if exists "admin manages payments" on public.payments;
create policy "admin manages payments" on public.payments for all to authenticated using (public.is_breakthyme_admin()) with check (public.is_breakthyme_admin());

grant usage on schema public to authenticated;
grant select on public.profiles to authenticated;
grant select, insert, update, delete on public.jobs to authenticated;
grant select, insert, update, delete on public.applications to authenticated;
grant select, insert, update, delete on public.attendance to authenticated;
grant select, insert, update, delete on public.payments to authenticated;
