-- Initial contract. Apply once, after inspecting the destination project.
-- No device or user is provisioned automatically. Do not put credentials here.
begin;
create schema if not exists private;
revoke all on schema private from public;

create table public.devices (
  id text primary key check (length(id) between 1 and 80),
  owner uuid not null references auth.users(id),
  name text not null,
  created_at timestamptz not null default now()
);
create index devices_owner_idx on public.devices(owner);

create table public.sessions (
  id uuid primary key,
  device_id text not null references public.devices(id),
  started_at timestamptz not null,
  -- Last observed sample, not a claim that a disconnected session has ended.
  ended_at timestamptz not null,
  sample_count bigint not null,
  step_count integer not null,
  max_knee_angle real not null,
  angle_sum double precision not null,
  angle_square_sum double precision not null,
  load_ratio_sum double precision not null,
  load_ratio_count bigint not null,
  avg_heel_forefoot_ratio double precision generated always as
    (load_ratio_sum / nullif(load_ratio_count, 0)) stored,
  angle_variability double precision generated always as
    (sqrt(greatest(0::double precision,
      angle_square_sum / sample_count - power(angle_sum / sample_count, 2)))) stored
);
create index sessions_device_started_idx on public.sessions(device_id, started_at desc);

create table public.sensor_readings (
  id bigint generated always as identity primary key,
  device_id text not null references public.devices(id),
  session_id uuid not null,
  device_ts timestamptz not null,
  created_at timestamptz not null default now(),
  heel integer not null check (heel between 0 and 4095),
  ball integer not null check (ball between 0 and 4095),
  toe integer not null check (toe between 0 and 4095),
  thigh_ax real not null check (thigh_ax between -16 and 16),
  thigh_ay real not null check (thigh_ay between -16 and 16),
  thigh_az real not null check (thigh_az between -16 and 16),
  thigh_gx real not null check (thigh_gx between -2000 and 2000),
  thigh_gy real not null check (thigh_gy between -2000 and 2000),
  thigh_gz real not null check (thigh_gz between -2000 and 2000),
  shank_ax real not null check (shank_ax between -16 and 16),
  shank_ay real not null check (shank_ay between -16 and 16),
  shank_az real not null check (shank_az between -16 and 16),
  shank_gx real not null check (shank_gx between -2000 and 2000),
  shank_gy real not null check (shank_gy between -2000 and 2000),
  shank_gz real not null check (shank_gz between -2000 and 2000),
  knee_angle real not null check (knee_angle between -180 and 180),
  step_count integer not null check (step_count >= 0),
  unique (device_id, session_id, device_ts)
);
create index sensor_readings_device_created_idx
  on public.sensor_readings(device_id, created_at desc);
create index sensor_readings_session_time_idx
  on public.sensor_readings(session_id, device_ts);
create index sensor_readings_created_idx on public.sensor_readings(created_at);

alter table public.devices enable row level security;
alter table public.sessions enable row level security;
alter table public.sensor_readings enable row level security;
revoke all on public.devices, public.sessions, public.sensor_readings from anon, authenticated;
grant select on public.devices, public.sessions, public.sensor_readings to authenticated;
grant insert on public.sensor_readings to anon;
grant usage on sequence public.sensor_readings_id_seq to anon;

-- Anon intentionally has no identity and no SELECT on devices. This narrowly
-- scoped private lookup is the only definer helper callable by anon. It returns
-- one boolean, never owner information. Ownership does NOT authenticate hardware:
-- anyone with the public key and a known device ID can forge data (demo path).
create function private.known_device(candidate text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.devices where id = candidate);
$$;
revoke all on function private.known_device(text) from public, authenticated;
grant usage on schema private to anon;
grant execute on function private.known_device(text) to anon;

create policy devices_owner_read on public.devices for select to authenticated
  using (owner = (select auth.uid()));
create policy readings_device_insert on public.sensor_readings for insert to anon
  with check (private.known_device(device_id));
create policy readings_owner_read on public.sensor_readings for select to authenticated
  using (device_id in (select id from public.devices where owner = (select auth.uid())));
create policy sessions_owner_read on public.sessions for select to authenticated
  using (device_id in (select id from public.devices where owner = (select auth.uid())));

-- A timed-out POST may have committed. Deduplicate retries without granting
-- anon SELECT (PostgREST upsert/conflict targets otherwise require SELECT).
create function private.deduplicate_reading() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.device_id || new.session_id::text, 0));
  if exists (select 1 from public.sensor_readings
    where device_id = new.device_id and session_id = new.session_id and device_ts = new.device_ts) then
    return null;
  end if;
  return new;
end;
$$;
revoke all on function private.deduplicate_reading() from public, anon, authenticated;
create trigger deduplicate_reading before insert on public.sensor_readings
  for each row execute function private.deduplicate_reading();

-- Summaries survive raw-row retention. A statement trigger aggregates each batch
-- once; duplicate retries contribute no extra samples.
create function private.summarize_readings() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if exists (
    select 1 from inserted r join public.sessions s on s.id = r.session_id
    where s.device_id <> r.device_id
  ) or exists (
    select session_id from inserted group by session_id having count(distinct device_id) > 1
  ) then
    raise exception 'Session belongs to a different device';
  end if;
  insert into public.sessions as s
    (id, device_id, started_at, ended_at, sample_count, step_count, max_knee_angle,
     angle_sum, angle_square_sum, load_ratio_sum, load_ratio_count)
  select session_id, device_id, min(device_ts), max(device_ts), count(*),
    max(step_count), max(abs(knee_angle)), sum(knee_angle::double precision),
    sum(power(knee_angle::double precision, 2)),
    coalesce(sum(heel::double precision / nullif(ball + toe, 0)), 0),
    count(*) filter (where ball + toe > 0)
  from inserted group by session_id, device_id
  on conflict (id) do update set
    started_at = least(s.started_at, excluded.started_at),
    ended_at = greatest(s.ended_at, excluded.ended_at),
    sample_count = s.sample_count + excluded.sample_count,
    step_count = greatest(s.step_count, excluded.step_count),
    max_knee_angle = greatest(s.max_knee_angle, excluded.max_knee_angle),
    angle_sum = s.angle_sum + excluded.angle_sum,
    angle_square_sum = s.angle_square_sum + excluded.angle_square_sum,
    load_ratio_sum = s.load_ratio_sum + excluded.load_ratio_sum,
    load_ratio_count = s.load_ratio_count + excluded.load_ratio_count
  where s.device_id = excluded.device_id;
  -- Reject even a concurrent collision rather than silently accepting the row.
  if exists (select 1 from inserted r join public.sessions s on s.id = r.session_id
             where s.device_id <> r.device_id) then
    raise exception 'Session belongs to a different device';
  end if;
  return null;
end;
$$;
revoke all on function private.summarize_readings() from public, anon, authenticated;
create trigger summarize_readings after insert on public.sensor_readings
  referencing new table as inserted for each statement
  execute function private.summarize_readings();

alter publication supabase_realtime add table public.sensor_readings;
commit;
