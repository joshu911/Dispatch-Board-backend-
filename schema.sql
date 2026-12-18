-- =====================================================================
-- Eezy Schedule — database schema (plain PostgreSQL, works on Aiven)
--
-- Do NOT paste this into the Aiven SQL editor (it allows only 10
-- statements per run). Run it from the project folder instead:
--     node --env-file=.env.local scripts/db-setup.mjs
--
-- Safe to run again and again: existing tables and data are kept,
-- functions and triggers are refreshed.
--
-- Tables
--   locations          branches technicians work from (YWCA, Kikuyu, ...)
--   technicians        every tech: name, role, home location
--   technician_leave   who is off, from start_date to end_date
--   inbound_emails     every jobcard email exactly as received (never lost)
--   jobcards           the schedule itself — what the grid shows
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. TABLES
-- ---------------------------------------------------------------------
create table if not exists public.locations (
  id          uuid primary key default gen_random_uuid(),
  name        text not null unique,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.technicians (
  id             uuid primary key default gen_random_uuid(),
  full_name      text not null,
  role           text not null default 'Technician'
                 constraint technicians_role_check
                 check (role in ('Technician', 'Supervisor', 'Trainee', 'Rider', 'QC')),
  location_id    uuid references public.locations (id) on delete set null,
  base_spot      text not null default '',         -- exact place within the location, e.g. "Rubis Petrol Station"
  is_active      boolean not null default true,    -- false = left the company; history is kept
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index if not exists technicians_location_idx on public.technicians (location_id);

create table if not exists public.technician_leave (
  id             uuid primary key default gen_random_uuid(),
  technician_id  uuid not null references public.technicians (id) on delete cascade,
  leave_type     text not null default 'Annual leave',   -- Annual leave, Sick leave, Off day, ...
  start_date     date not null,
  end_date       date not null,
  status         text not null default 'Approved' check (status in ('Approved', 'Pending', 'Rejected')),
  notes          text not null default '',
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint leave_dates_in_order check (end_date >= start_date)
);
create index if not exists technician_leave_lookup_idx on public.technician_leave (technician_id, start_date, end_date);

-- Raw copy of every jobcard email. If reading an email fails, it stays
-- here with parse_status = 'failed' instead of disappearing.
create table if not exists public.inbound_emails (
  id            uuid primary key default gen_random_uuid(),
  message_id    text not null unique,   -- the email's own ID: the same email can never be saved twice
  from_address  text not null,
  subject       text not null default '',
  body_text     text not null default '',
  received_at   timestamptz not null,
  parse_status  text not null default 'new' check (parse_status in ('new', 'parsed', 'failed', 'ignored')),
  parse_error   text,
  created_at    timestamptz not null default now()
);
create index if not exists inbound_emails_status_idx on public.inbound_emails (parse_status, received_at);

create table if not exists public.jobcards (
  id                   uuid primary key default gen_random_uuid(),
  jc_ref               text not null unique,            -- e.g. JC12345
  client               text not null default '',
  service_type         text not null
                       check (service_type in ('Valuation', 'Installation', 'De-installation', 'Inspection')),
  technician_id        uuid references public.technicians (id) on delete set null,
  location_id          uuid references public.locations (id) on delete set null,
  scheduled_date       date,                            -- Nairobi local date
  start_time           time,                            -- Nairobi local time
  duration_min         integer not null default 60 check (duration_min between 1 and 720),
  status               text not null default 'Pending'
                       check (status in ('Scheduled', 'In progress', 'Completed', 'Pending', 'Cancelled')),
  notes                text not null default '',
  source               text not null default 'Dispatcher entry',   -- 'Email', 'Dispatcher entry', ...
  email_id             uuid references public.inbound_emails (id) on delete set null,
  received_at          timestamptz not null default now(),
  assigned_by          text,
  assigned_at          timestamptz,
  -- Filled in by the database (see check_jobcard_conflicts). Do not set by hand.
  conflict_type        text check (conflict_type in ('overlap', 'leave')),
  conflict_jobcard_id  uuid references public.jobcards (id) on delete set null,
  -- Goes up by 1 on every save, so a stale edit from another screen can be detected.
  version              integer not null default 1,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  -- A job on the board must say who, which day and what time.
  constraint scheduled_jobs_are_complete check (
    status not in ('Scheduled', 'In progress')
    or (technician_id is not null and scheduled_date is not null and start_time is not null)
  )
);
create index if not exists jobcards_day_idx on public.jobcards (scheduled_date, technician_id);
create index if not exists jobcards_status_idx on public.jobcards (status);


-- ---------------------------------------------------------------------
-- 2. AUTOMATIC FIELDS
-- ---------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists locations_updated_at on public.locations;
create trigger locations_updated_at before update on public.locations
  for each row execute function public.set_updated_at();

drop trigger if exists technicians_updated_at on public.technicians;
create trigger technicians_updated_at before update on public.technicians
  for each row execute function public.set_updated_at();

drop trigger if exists technician_leave_updated_at on public.technician_leave;
create trigger technician_leave_updated_at before update on public.technician_leave
  for each row execute function public.set_updated_at();

drop trigger if exists jobcards_updated_at on public.jobcards;
create trigger jobcards_updated_at before update on public.jobcards
  for each row execute function public.set_updated_at();

create or replace function public.bump_jobcard_version()
returns trigger language plpgsql as $$
begin
  new.version := old.version + 1;
  return new;
end $$;

drop trigger if exists jobcards_version on public.jobcards;
create trigger jobcards_version before update on public.jobcards
  for each row execute function public.bump_jobcard_version();


-- ---------------------------------------------------------------------
-- 3. DOUBLE-BOOKING AND LEAVE CHECK
-- Runs whenever a jobcard's tech, day, time, length or status is saved.
--   • tech on approved leave that day           → conflict_type = 'leave'
--   • time overlaps another live job (uses duration, so 08:00 for 3h
--     clashes with 09:00)                         → conflict_type = 'overlap'
--   • a NEW jobcard that clashes goes to 'Pending' for a dispatcher;
--     the existing booking is never moved.
-- The lock makes two saves for the same tech + day take turns, so two
-- emails arriving at once can't both take the same slot.
-- ---------------------------------------------------------------------
create or replace function public.check_jobcard_conflicts()
returns trigger language plpgsql as $$
declare
  new_start  timestamp;
  new_end    timestamp;
  clash_id   uuid;
begin
  new.conflict_type := null;
  new.conflict_jobcard_id := null;

  if new.technician_id is null
     or new.scheduled_date is null
     or new.start_time is null
     or new.status in ('Cancelled', 'Completed') then
    return new;
  end if;

  perform pg_advisory_xact_lock(hashtext(new.technician_id::text || new.scheduled_date::text));

  if exists (
    select 1 from public.technician_leave l
    where l.technician_id = new.technician_id
      and l.status = 'Approved'
      and new.scheduled_date between l.start_date and l.end_date
  ) then
    new.conflict_type := 'leave';
  else
    new_start := new.scheduled_date + new.start_time;
    new_end   := new_start + make_interval(mins => new.duration_min);

    select j.id into clash_id
    from public.jobcards j
    where j.technician_id = new.technician_id
      and j.scheduled_date = new.scheduled_date
      and j.id <> new.id
      and j.status in ('Scheduled', 'In progress')
      and (j.scheduled_date + j.start_time) < new_end
      and new_start < (j.scheduled_date + j.start_time) + make_interval(mins => j.duration_min)
    order by j.start_time
    limit 1;

    if clash_id is not null then
      new.conflict_type := 'overlap';
      new.conflict_jobcard_id := clash_id;
    end if;
  end if;

  if tg_op = 'INSERT' and new.conflict_type is not null and new.status = 'Scheduled' then
    new.status := 'Pending';
  end if;

  return new;
end $$;

drop trigger if exists jobcards_conflicts on public.jobcards;
create trigger jobcards_conflicts
  before insert or update of technician_id, scheduled_date, start_time, duration_min, status
  on public.jobcards
  for each row execute function public.check_jobcard_conflicts();


-- ---------------------------------------------------------------------
-- 4. REAL-TIME SIGNAL
-- After every saved change, Postgres announces it on the channel
-- "eezy_changes" with a small message: {"table","op","id"}.
-- The web app's event handler listens to this channel, loads the row
-- and pushes it to open screens. Postgres only sends the message once
-- the save is final, so screens never see a change that was undone.
-- ---------------------------------------------------------------------
create or replace function public.notify_change()
returns trigger language plpgsql as $$
declare
  row_id uuid;
begin
  if tg_op = 'DELETE' then
    row_id := old.id;
  else
    row_id := new.id;
  end if;

  perform pg_notify(
    'eezy_changes',
    json_build_object('table', tg_table_name, 'op', tg_op, 'id', row_id)::text
  );
  return null;
end $$;

drop trigger if exists jobcards_notify on public.jobcards;
create trigger jobcards_notify after insert or update or delete on public.jobcards
  for each row execute function public.notify_change();

drop trigger if exists technicians_notify on public.technicians;
create trigger technicians_notify after insert or update or delete on public.technicians
  for each row execute function public.notify_change();

drop trigger if exists technician_leave_notify on public.technician_leave;
create trigger technician_leave_notify after insert or update or delete on public.technician_leave
  for each row execute function public.notify_change();

drop trigger if exists locations_notify on public.locations;
create trigger locations_notify after insert or update or delete on public.locations
  for each row execute function public.notify_change();


-- ---------------------------------------------------------------------
-- 5. ACCESS
-- Two database users besides the admin (both created by db-setup.mjs):
--   eezy_app  — the web app. Reads everything, adds and edits.
--               Cannot delete jobcards (cancel instead, history stays)
--               and cannot change table structure.
--   eezy_n8n  — the email importer. Saves emails and new jobcards,
--               looks up techs and locations. Nothing else.
-- Row-level rules from the earlier Supabase version are switched off:
-- here, who-can-do-what is decided by these two users.
-- ---------------------------------------------------------------------
alter table public.locations        disable row level security;
alter table public.technicians      disable row level security;
alter table public.technician_leave disable row level security;
alter table public.inbound_emails   disable row level security;
alter table public.jobcards         disable row level security;

grant usage on schema public to eezy_app, eezy_n8n;

grant select, insert, update, delete on public.locations, public.technicians, public.technician_leave to eezy_app;
grant select, insert, update         on public.jobcards                                            to eezy_app;
grant select                         on public.inbound_emails                                      to eezy_app;

grant select                 on public.locations, public.technicians, public.technician_leave to eezy_n8n;
grant select, insert         on public.inbound_emails, public.jobcards                        to eezy_n8n;
grant update (parse_status, parse_error) on public.inbound_emails                             to eezy_n8n;
