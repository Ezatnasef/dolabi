create unique index if not exists clothing_items_id_user_id_key
  on public.clothing_items (id, user_id);

create table if not exists public.try_on_jobs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  garment_id uuid,
  person_image_path text not null,
  result_image_path text not null,
  status text not null default 'awaiting_upload'
    check (status in ('awaiting_upload', 'queued', 'processing', 'completed', 'failed', 'cancelled', 'expired')),
  error_code text
    check (error_code is null or error_code in (
      'INVALID_IMAGE', 'UNSUPPORTED_IMAGE', 'IMAGE_TOO_LARGE', 'GARMENT_NOT_FOUND',
      'GPU_UNAVAILABLE', 'MODEL_LOAD_FAILED', 'CUDA_OUT_OF_MEMORY',
      'INFERENCE_TIMEOUT', 'STORAGE_DOWNLOAD_FAILED', 'STORAGE_UPLOAD_FAILED', 'JOB_LEASE_LOST',
      'WORKER_RESTARTED', 'DATABASE_UPDATE_FAILED'
    )),
  error_message text,
  attempts integer not null default 0 check (attempts between 0 and 5),
  idempotency_key uuid not null,
  worker_id text,
  worker_lease_token uuid,
  worker_lease_until timestamptz,
  completed_lease_token uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  started_at timestamptz,
  completed_at timestamptz,
  person_deleted_at timestamptz,
  expires_at timestamptz not null,
  cancel_requested_at timestamptz,
  saved_at timestamptz,
  deleted_at timestamptz,
  unique (user_id, idempotency_key),
  unique (person_image_path),
  unique (result_image_path),
  foreign key (garment_id, user_id)
    references public.clothing_items(id, user_id) on delete set null (garment_id),
  check (person_image_path = user_id::text || '/' || id::text || '/person.png'),
  check (
    result_image_path like user_id::text || '/' || id::text || '/result-%.png'
    and right(result_image_path, 4) = '.png'
  ),
  check (
    (status = 'processing' and worker_lease_token is not null and worker_lease_until is not null)
    or (status <> 'processing' and worker_lease_token is null and worker_lease_until is null)
  ),
  check (error_message is null or length(error_message) <= 240)
);

create index if not exists try_on_jobs_user_created_idx
  on public.try_on_jobs (user_id, created_at desc)
  where deleted_at is null;
create index if not exists try_on_jobs_queue_idx
  on public.try_on_jobs (created_at)
  where status = 'queued';
create index if not exists try_on_jobs_expiry_idx
  on public.try_on_jobs (expires_at)
  where status in ('awaiting_upload', 'failed', 'completed', 'expired');
create index if not exists try_on_jobs_lease_idx
  on public.try_on_jobs (worker_lease_until)
  where status = 'processing';

alter table public.try_on_jobs enable row level security;
revoke all on public.try_on_jobs from anon, authenticated;
grant select (
  id, user_id, garment_id, status, error_code, error_message, attempts,
  created_at, updated_at, started_at, completed_at, expires_at,
  cancel_requested_at, saved_at
) on public.try_on_jobs to authenticated;
drop policy if exists "Users read their try-on jobs" on public.try_on_jobs;
create policy "Users read their try-on jobs"
on public.try_on_jobs for select
to authenticated
using (user_id = auth.uid() and deleted_at is null);

create or replace function public.try_on_can_upload_person(p_object_name text)
returns boolean
language sql
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.try_on_jobs j
    where j.user_id = auth.uid()
      and j.status = 'awaiting_upload'
      and j.person_image_path = p_object_name
      and j.deleted_at is null
      and j.expires_at > now()
  );
$$;

create or replace function public.try_on_can_read_result(p_object_name text)
returns boolean
language sql
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.try_on_jobs j
    where j.user_id = auth.uid()
      and j.result_image_path = p_object_name
      and j.status = 'completed'
      and j.deleted_at is null
      and (j.expires_at > now() or j.saved_at is not null)
  );
$$;

create or replace function public.try_on_can_delete_media(p_object_name text)
returns boolean
language sql
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.try_on_jobs j
    where j.user_id = auth.uid()
      and (j.person_image_path = p_object_name or j.result_image_path = p_object_name)
  );
$$;

revoke all on function public.try_on_can_upload_person(text) from public, anon;
revoke all on function public.try_on_can_read_result(text) from public, anon;
revoke all on function public.try_on_can_delete_media(text) from public, anon;
grant execute on function public.try_on_can_upload_person(text) to authenticated;
grant execute on function public.try_on_can_read_result(text) to authenticated;
grant execute on function public.try_on_can_delete_media(text) to authenticated;

drop trigger if exists try_on_jobs_set_updated_at on public.try_on_jobs;
create trigger try_on_jobs_set_updated_at
before update on public.try_on_jobs
for each row execute function public.set_updated_at();

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('try-on-media', 'try-on-media', false, 20971520, array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do update
set public = false,
    file_size_limit = 20971520,
    allowed_mime_types = array['image/png', 'image/jpeg', 'image/webp'];

drop policy if exists "Try-on owners upload pending person images" on storage.objects;
create policy "Try-on owners upload pending person images"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'try-on-media'
  and public.try_on_can_upload_person(storage.objects.name)
);

drop policy if exists "Try-on owners read their result images" on storage.objects;
create policy "Try-on owners read their result images"
on storage.objects for select to authenticated
using (
  bucket_id = 'try-on-media'
  and public.try_on_can_read_result(storage.objects.name)
);

drop policy if exists "Try-on owners delete their media" on storage.objects;
create policy "Try-on owners delete their media"
on storage.objects for delete to authenticated
using (
  bucket_id = 'try-on-media'
  and public.try_on_can_delete_media(storage.objects.name)
);

create or replace function public.claim_try_on_job(
  p_worker_id text,
  p_lease_seconds integer,
  p_max_attempts integer default 3,
  p_abandoned_retention_hours integer default 24
)
returns table (
  id uuid,
  user_id uuid,
  garment_id uuid,
  person_image_path text,
  result_image_path text,
  worker_lease_token uuid,
  worker_lease_until timestamptz,
  attempts integer,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  claimed_id uuid;
  lease_token uuid;
begin
  if p_worker_id is null or length(p_worker_id) not between 1 and 80
     or p_lease_seconds not between 60 and 600
     or p_max_attempts not between 1 and 5
     or p_abandoned_retention_hours not between 1 and 168 then
    raise exception 'invalid claim parameters' using errcode = '22023';
  end if;

  update public.try_on_jobs
  set status = 'failed',
      error_code = 'WORKER_RESTARTED',
      error_message = 'Processing stopped unexpectedly. Please try again.',
      worker_id = null,
      worker_lease_token = null,
      worker_lease_until = null,
      expires_at = now() + make_interval(hours => p_abandoned_retention_hours)
  where status = 'processing'
    and worker_lease_until < now()
    and attempts >= p_max_attempts;

  select j.id into claimed_id
  from public.try_on_jobs j
  where j.deleted_at is null
    and j.attempts < p_max_attempts
    and j.expires_at > now()
    and (
      j.status = 'queued'
      or (j.status = 'processing' and j.worker_lease_until < now())
    )
  order by j.created_at
  limit 1
  for update skip locked;

  if claimed_id is null then
    return;
  end if;

  lease_token := gen_random_uuid();
  return query
  update public.try_on_jobs j
  set status = 'processing',
      worker_id = p_worker_id,
      worker_lease_token = lease_token,
      worker_lease_until = now() + make_interval(secs => p_lease_seconds),
      expires_at = now() + make_interval(hours => p_abandoned_retention_hours),
      attempts = j.attempts + 1,
      started_at = coalesce(j.started_at, now()),
      result_image_path = j.user_id::text || '/' || j.id::text || '/result-' || lease_token::text || '.png',
      error_code = null,
      error_message = null
  where j.id = claimed_id
  returning j.id, j.user_id, j.garment_id, j.person_image_path,
    j.result_image_path, j.worker_lease_token, j.worker_lease_until, j.attempts, j.created_at;
end;
$$;

create or replace function public.heartbeat_try_on_job(
  p_job_id uuid,
  p_lease_token uuid,
  p_lease_seconds integer,
  p_abandoned_retention_hours integer default 24
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  touched integer;
begin
  if p_lease_seconds not between 60 and 600
     or p_abandoned_retention_hours not between 1 and 168 then
    raise exception 'invalid lease duration' using errcode = '22023';
  end if;
  update public.try_on_jobs
  set worker_lease_until = now() + make_interval(secs => p_lease_seconds),
      expires_at = now() + make_interval(hours => p_abandoned_retention_hours)
  where id = p_job_id
    and status = 'processing'
    and worker_lease_token = p_lease_token
    and worker_lease_until > now()
    and cancel_requested_at is null
    and deleted_at is null;
  get diagnostics touched = row_count;
  return touched = 1;
end;
$$;

create or replace function public.complete_try_on_job(
  p_job_id uuid,
  p_lease_token uuid,
  p_retention_days integer default 30
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  touched integer;
begin
  if p_retention_days not between 1 and 365 then
    raise exception 'invalid retention period' using errcode = '22023';
  end if;
  update public.try_on_jobs
  set status = 'completed',
      completed_at = now(),
      completed_lease_token = p_lease_token,
      expires_at = now() + make_interval(days => p_retention_days),
      error_code = null,
      error_message = null,
      worker_id = null,
      worker_lease_token = null,
      worker_lease_until = null
  where id = p_job_id
    and status = 'processing'
    and worker_lease_token = p_lease_token
    and worker_lease_until > now()
    and cancel_requested_at is null
    and deleted_at is null;
  get diagnostics touched = row_count;
  if touched = 1 then
    return true;
  end if;
  return exists (
    select 1
    from public.try_on_jobs
    where id = p_job_id
      and status = 'completed'
      and completed_lease_token = p_lease_token
  );
end;
$$;

create or replace function public.fail_try_on_job(
  p_job_id uuid,
  p_lease_token uuid,
  p_error_code text,
  p_error_message text,
  p_max_attempts integer default 3,
  p_abandoned_retention_hours integer default 24
)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  next_status text;
begin
  if p_max_attempts not between 1 and 5
     or p_abandoned_retention_hours not between 1 and 168 then
    raise exception 'invalid failure parameters' using errcode = '22023';
  end if;
  if p_error_code not in (
    'INVALID_IMAGE', 'UNSUPPORTED_IMAGE', 'IMAGE_TOO_LARGE', 'GARMENT_NOT_FOUND',
    'GPU_UNAVAILABLE', 'MODEL_LOAD_FAILED', 'CUDA_OUT_OF_MEMORY',
    'INFERENCE_TIMEOUT', 'STORAGE_DOWNLOAD_FAILED', 'STORAGE_UPLOAD_FAILED', 'JOB_LEASE_LOST',
    'WORKER_RESTARTED', 'DATABASE_UPDATE_FAILED'
  ) then
    raise exception 'invalid error code' using errcode = '22023';
  end if;
  update public.try_on_jobs j
  set status = case
        when p_error_code in ('INVALID_IMAGE', 'UNSUPPORTED_IMAGE', 'IMAGE_TOO_LARGE', 'GARMENT_NOT_FOUND')
          or j.attempts >= p_max_attempts then 'failed'
        else 'queued'
      end,
      error_code = p_error_code,
      error_message = left(coalesce(p_error_message, 'Try-on processing failed.'), 240),
      worker_id = null,
      worker_lease_token = null,
      worker_lease_until = null,
      expires_at = case
        when p_error_code in ('INVALID_IMAGE', 'UNSUPPORTED_IMAGE', 'IMAGE_TOO_LARGE', 'GARMENT_NOT_FOUND')
          or j.attempts >= p_max_attempts then now() + make_interval(hours => p_abandoned_retention_hours)
        else j.expires_at
      end
  where j.id = p_job_id
    and j.status = 'processing'
    and j.worker_lease_token = p_lease_token
    and j.worker_lease_until > now()
    and j.cancel_requested_at is null
    and j.deleted_at is null
  returning j.status into next_status;
  return next_status;
end;
$$;

revoke all on function public.claim_try_on_job(text, integer, integer, integer) from public, anon, authenticated;
revoke all on function public.heartbeat_try_on_job(uuid, uuid, integer, integer) from public, anon, authenticated;
revoke all on function public.complete_try_on_job(uuid, uuid, integer) from public, anon, authenticated;
revoke all on function public.fail_try_on_job(uuid, uuid, text, text, integer, integer) from public, anon, authenticated;
grant execute on function public.claim_try_on_job(text, integer, integer, integer) to service_role;
grant execute on function public.heartbeat_try_on_job(uuid, uuid, integer, integer) to service_role;
grant execute on function public.complete_try_on_job(uuid, uuid, integer) to service_role;
grant execute on function public.fail_try_on_job(uuid, uuid, text, text, integer, integer) to service_role;
