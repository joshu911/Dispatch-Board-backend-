-- =====================================================================
-- Eezy Schedule — real team from the "Fitment yard descriptions" sheet
-- DBeaver: paste all → Alt+X. Safe to run twice: existing names are skipped.
--
-- Columns per tech: name, role, location, base spot
--   role       Technician | Supervisor | Trainee | Rider | QC
--   base spot  the exact place written after the name in the sheet
-- Free Lance NBI techs use their area (column next to their name) as location.
-- =====================================================================

insert into public.locations (name) values
  ('YWCA'),
  ('Kikuyu'),
  ('Westlands'),
  ('Kangundo Road - Njiru/Tala/Utawala'),
  ('Syokimau/Mombasa Road/Katani'),
  ('Industrial Area/Eastleigh'),
  ('Kangundo Road - Umoja/Kayole'),
  ('Ruiru Yard'),
  ('Ruiru/Thika'),
  ('Kiambu Road'),
  ('Applewood'),
  ('Diphine Yard'),
  ('Blackbird/Kisumu'),
  ('Kamaliza Yard'),
  ('Eezy Yard Nakuru'),
  ('Embu'),
  ('Kitengela'),
  ('Narok Town'),
  ('Kisii Region'),
  ('Naivasha Region'),
  ('Church of God Buruburu'),
  ('Kitale'),
  ('Rongai'),
  ('Homabay'),
  ('Nyahururu'),
  ('Kilifi'),
  ('Mombasa')
on conflict (name) do nothing;

insert into public.technicians (full_name, role, location_id, base_spot)
select t.full_name, t.role, l.id, t.base_spot
from (values
  -- YWCA
  ('Leonard Mtila',        'Supervisor', 'YWCA', ''),
  ('Moreen Nduta',         'Trainee', 'YWCA', ''),
  ('Poline Keziah',        'Technician', 'YWCA', ''),
  ('Tony Mbeja',           'Trainee', 'YWCA', ''),
  ('Elton Ayongah',        'Trainee', 'YWCA', ''),
  ('Francis Njenga',       'Trainee', 'YWCA', ''),
  ('Stephen Muhandia',     'QC', 'YWCA', ''),
  -- Free Lance NBI (location = their area)
  ('Brian Onyango',        'Technician',  'Kikuyu', ''),
  ('John Mwendwa',         'Technician',  'Westlands', ''),
  ('Wilson Mbuthia',       'Technician',  'Kangundo Road - Njiru/Tala/Utawala', ''),
  ('Micah Barasa',         'Rider',  'Syokimau/Mombasa Road/Katani', ''),
  ('Simon Nzioka',         'Rider',  'Industrial Area/Eastleigh', ''),
  ('Lawrence Ngari',       'Rider',  'Kangundo Road - Umoja/Kayole', ''),
  ('Reuben Oriero',        'QC', null, ''),
  -- Ruiru Yard
  ('Duncan Mugo',          'Technician', 'Ruiru Yard', ''),
  ('Deus Saka',            'Technician', 'Ruiru Yard', ''),
  ('Joseph Musee',         'Technician', 'Ruiru Yard', ''),
  ('Dennis Maina',         'Technician', 'Ruiru Yard', ''),
  -- Freelance Ruiru/Thika
  ('Junelily Maina',       'Technician',  'Ruiru/Thika', 'Quickmart'),
  ('Francis Thuo',         'Technician',  'Ruiru/Thika', ''),
  ('Charles Mburu',        'Technician',  'Ruiru/Thika', ''),
  -- Kiambu Road
  ('Frank Omondi',         'Rider', 'Kiambu Road', ''),
  ('Francis Mugo',         'Rider', 'Kiambu Road', ''),
  -- Applewood
  ('Simon Chege',          'Technician', 'Applewood', ''),
  ('Moses Mwakisha',       'Trainee', 'Applewood', ''),
  -- Diphine Yard
  ('Ben Kamau',            'Technician', 'Diphine Yard', ''),
  ('Paul Rumba',           'Trainee', 'Diphine Yard', ''),
  -- Blackbird/Kisumu
  ('Gradus Omondi',        'Technician',  'Blackbird/Kisumu', ''),
  ('Sarah Ouma',           'Technician', 'Blackbird/Kisumu', ''),
  ('Kevin Otieno',         'Technician', 'Blackbird/Kisumu', ''),
  -- Kamaliza Yard
  ('Silas Kigwegwe',       'Technician',  'Kamaliza Yard', ''),
  ('Sammy Walukano',       'Technician',  'Kamaliza Yard', ''),
  ('Joseph Kimutai',       'Technician', 'Kamaliza Yard', ''),
  ('Edwin Wekesa',         'Technician',  'Kamaliza Yard', ''),
  ('Lewis Njihia',         'Technician', 'Kamaliza Yard', ''),
  -- Eezy Yard Nakuru
  ('Benson Kamau',         'Technician',  'Eezy Yard Nakuru', ''),
  ('Brian Mbabu',          'Technician', 'Eezy Yard Nakuru', ''),
  ('Samuel Maina',         'Technician', 'Eezy Yard Nakuru', ''),
  -- Embu
  ('Victor Kamau',         'Technician', 'Embu', ''),
  ('Eric Waithanji',       'Technician', 'Embu', ''),
  ('Ishmael Wanjau',       'QC', 'Embu', ''),
  -- Kitengela
  ('Meshack Mutua',        'Technician',  'Kitengela', ''),
  ('Christopher Kalewa',   'Technician', 'Kitengela', ''),
  -- Narok Town
  ('Dennis Ndege',         'Technician', 'Narok Town', 'Rubis Petrol Station'),
  ('Emmanuel Biwott',      'Technician',  'Narok Town', ''),
  -- Kisii Region
  ('Peter Mwenji',         'Technician',  'Kisii Region', ''),
  ('Andrew Mogire',        'Technician', 'Kisii Region', 'Gusii Stadium'),
  ('Stephen Omondi',       'Technician',  'Kisii Region', ''),
  -- Naivasha Region
  ('Daniel Mbuthia',       'Technician', 'Naivasha Region', 'Naivasha Town'),
  ('Robert Githaiga',      'Technician',  'Naivasha Region', ''),
  -- Church of God Buruburu
  ('Stephany Omondi',      'Technician', 'Church of God Buruburu', ''),
  ('Benson Kiplangat',     'Technician', 'Church of God Buruburu', ''),
  ('Peterson Wambugu',     'Technician', 'Church of God Buruburu', ''),
  -- Kitale
  ('Simon Miyoyo',         'Technician', 'Kitale', ''),
  ('Kepha Sitati',         'Technician', 'Kitale', 'Mega Centre'),
  -- Rongai
  ('Dennis Wanyoike',      'Technician', 'Rongai', ''),
  ('Peninah Kinyanjui',    'Technician', 'Rongai', ''),
  -- Homabay / Nyahururu / Kilifi
  ('Dickson Ashira',       'Technician', 'Homabay', ''),
  ('Dickson Karani',       'Technician', 'Nyahururu', ''),
  ('Dominic Musyoka',      'Technician', 'Kilifi', 'Malindi'),
  -- Mombasa
  ('Norman Mwaumba Mwakoi','Technician', 'Mombasa', ''),
  ('Rodger Mlughu',        'Technician', 'Mombasa', ''),
  ('Thomas Jomo',          'Technician', 'Mombasa', 'Jubilee Archade'),
  ('Victor Langat',        'Technician', 'Mombasa', 'Blackbird Yard')
) as t (full_name, role, location_name, base_spot)
left join public.locations l on l.name = t.location_name
where not exists (select 1 from public.technicians x where x.full_name = t.full_name);
