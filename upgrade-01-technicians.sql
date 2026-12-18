-- =====================================================================
-- Upgrade 01 — technicians table (run ONCE on the existing Aiven database)
-- DBeaver: paste all → Alt+X. Safe to run twice.
--
--   • removes avatar_color (the app picks a colour itself)
--   • new roles: Technician, Supervisor, Trainee, Rider, QC
--   • adds base_spot (exact place, e.g. "Quickmart")
--   • removes placeholder techs from the old seed that had the old roles
--     (Valuer / Elite) and no jobcards or leave yet, so the new seed can add
--     them with their real location and role. Same for the unused
--     "Buru Buru" location (now "Church of God Buruburu").
-- =====================================================================

alter table public.technicians drop column if exists avatar_color;
alter table public.technicians drop column if exists is_freelancer;
alter table public.technicians add column if not exists base_spot text not null default '';

delete from public.technicians t
where t.role in ('Valuer', 'Elite')
  and not exists (select 1 from public.jobcards j where j.technician_id = t.id)
  and not exists (select 1 from public.technician_leave l where l.technician_id = t.id);

-- Anyone left on an old role (because they already have jobs) becomes "Technician".
update public.technicians set role = 'Technician' where role in ('Valuer', 'Elite');

delete from public.locations l
where l.name = 'Buru Buru'
  and not exists (select 1 from public.technicians t where t.location_id = l.id)
  and not exists (select 1 from public.jobcards j where j.location_id = l.id);

alter table public.technicians drop constraint if exists technicians_role_check;
alter table public.technicians alter column role set default 'Technician';
alter table public.technicians add constraint technicians_role_check
  check (role in ('Technician', 'Supervisor', 'Trainee', 'Rider', 'QC'));
