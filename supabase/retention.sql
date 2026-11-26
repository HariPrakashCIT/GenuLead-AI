-- Run as project administrator once. Requires pg_cron enabled in Supabase.
-- Explicit opt-in: removes RAW telemetry older than seven days, never summaries.
select cron.schedule('sensor-readings-retention', '17 * * * *',
  $$delete from public.sensor_readings where created_at < now() - interval '7 days'$$);
