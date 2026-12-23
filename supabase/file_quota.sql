-- CarCare – per-user storage quota for the carcare-files Edge Function.
--
-- Applied to the CarCare Supabase project. Run once in its SQL editor,
-- after storage_policies.sql, when setting the project up again. See
-- docs/architecture/environments.md ("Supabase file storage setup") and
-- docs/architecture/architecture.md §8.4.
--
-- Model:
--   * carcare_file_usage: one row per Firebase user; used_bytes is the sum
--     of all recorded files of that user, pending (upload in progress) and
--     stored.
--   * carcare_file_objects: one row per file with its exact size.
--   * Every function first locks the user's usage row (SELECT … FOR
--     UPDATE). Operations of one user therefore run one after another, so
--     concurrent uploads cannot pass the check together; different users
--     never wait for each other.
--   * The limit is passed by the function (default 100 MB); the database
--     enforces used_bytes >= 0 and that every path is below users/{uid}/.
--
-- Access: only the Edge Function (service role) may use these objects. RLS
-- is enabled with no policy, and table and function privileges are revoked
-- from anon and authenticated (Supabase grants them by default).

create table if not exists public.carcare_file_usage (
  user_id    text primary key check (user_id ~ '^[A-Za-z0-9]{1,128}$'),
  used_bytes bigint not null default 0 check (used_bytes >= 0)
);

create table if not exists public.carcare_file_objects (
  path       text primary key,
  user_id    text not null references public.carcare_file_usage (user_id),
  size_bytes bigint not null check (size_bytes >= 0),
  state      text not null check (state in ('pending', 'stored')),
  created_at timestamptz not null default now(),
  check (starts_with(path, 'users/' || user_id || '/'))
);

create index if not exists carcare_file_objects_user_state
  on public.carcare_file_objects (user_id, state, created_at);

alter table public.carcare_file_usage enable row level security;
alter table public.carcare_file_objects enable row level security;
revoke all on table public.carcare_file_usage from anon, authenticated;
revoke all on table public.carcare_file_objects from anon, authenticated;
-- Explicit, instead of relying on Supabase's default grants. The service
-- role bypasses RLS on Supabase.
grant select, insert, update, delete on table public.carcare_file_usage to service_role;
grant select, insert, update, delete on table public.carcare_file_objects to service_role;

-- Reserves p_size bytes for p_path if the user stays within p_limit.
-- Returns {"ok": true} | {"ok": false, "reason": "exists"} |
-- {"ok": false, "reason": "quota_exceeded", "used_bytes", "limit_bytes"}.
create or replace function public.carcare_reserve_file(
  p_user_id text, p_path text, p_size bigint, p_limit bigint
) returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_used bigint;
begin
  if p_size < 0 or p_limit < 0
     or not starts_with(p_path, 'users/' || p_user_id || '/') then
    raise exception 'invalid reservation';
  end if;
  insert into public.carcare_file_usage (user_id) values (p_user_id)
    on conflict (user_id) do nothing;
  select used_bytes into v_used
    from public.carcare_file_usage where user_id = p_user_id for update;
  if exists (select 1 from public.carcare_file_objects where path = p_path) then
    return jsonb_build_object('ok', false, 'reason', 'exists');
  end if;
  if v_used + p_size > p_limit then
    return jsonb_build_object('ok', false, 'reason', 'quota_exceeded',
      'used_bytes', v_used, 'limit_bytes', p_limit);
  end if;
  update public.carcare_file_usage
    set used_bytes = used_bytes + p_size where user_id = p_user_id;
  insert into public.carcare_file_objects (path, user_id, size_bytes, state)
    values (p_path, p_user_id, p_size, 'pending');
  return jsonb_build_object('ok', true);
end;
$$;

-- Ends a reservation: kept as stored, or released. Idempotent.
create or replace function public.carcare_settle_file(
  p_user_id text, p_path text, p_stored boolean
) returns void
language plpgsql
set search_path = ''
as $$
declare
  v_size bigint;
begin
  perform 1 from public.carcare_file_usage
    where user_id = p_user_id for update;
  if p_stored then
    update public.carcare_file_objects set state = 'stored'
      where path = p_path and user_id = p_user_id and state = 'pending';
  else
    delete from public.carcare_file_objects
      where path = p_path and user_id = p_user_id and state = 'pending'
      returning size_bytes into v_size;
    if v_size is not null then
      update public.carcare_file_usage
        set used_bytes = used_bytes - v_size where user_id = p_user_id;
    end if;
  end if;
end;
$$;

-- Releases the sizes of stored files of the user that were deleted.
-- Idempotent: a path released once is gone.
create or replace function public.carcare_release_files(
  p_user_id text, p_paths text[]
) returns void
language plpgsql
set search_path = ''
as $$
declare
  v_total bigint;
begin
  perform 1 from public.carcare_file_usage
    where user_id = p_user_id for update;
  with removed as (
    delete from public.carcare_file_objects
      where user_id = p_user_id and state = 'stored' and path = any (p_paths)
      returning size_bytes
  )
  select coalesce(sum(size_bytes), 0) into v_total from removed;
  if v_total > 0 then
    update public.carcare_file_usage
      set used_bytes = used_bytes - v_total where user_id = p_user_id;
  end if;
end;
$$;

-- Paths of the user's stored files below p_prefix.
create or replace function public.carcare_stored_files(
  p_user_id text, p_prefix text
) returns text[]
language sql
stable
set search_path = ''
as $$
  select coalesce(array_agg(path order by path), '{}')
    from public.carcare_file_objects
    where user_id = p_user_id and state = 'stored'
      and starts_with(path, p_prefix);
$$;

-- Paths of the user's reservations older than p_seconds.
create or replace function public.carcare_stale_reservations(
  p_user_id text, p_seconds integer
) returns text[]
language sql
stable
set search_path = ''
as $$
  select coalesce(array_agg(path order by path), '{}')
    from public.carcare_file_objects
    where user_id = p_user_id and state = 'pending'
      and created_at < now() - make_interval(secs => p_seconds);
$$;

revoke all on function public.carcare_reserve_file(text, text, bigint, bigint)
  from public, anon, authenticated;
revoke all on function public.carcare_settle_file(text, text, boolean)
  from public, anon, authenticated;
revoke all on function public.carcare_release_files(text, text[])
  from public, anon, authenticated;
revoke all on function public.carcare_stored_files(text, text)
  from public, anon, authenticated;
revoke all on function public.carcare_stale_reservations(text, integer)
  from public, anon, authenticated;
grant execute on function public.carcare_reserve_file(text, text, bigint, bigint) to service_role;
grant execute on function public.carcare_settle_file(text, text, boolean) to service_role;
grant execute on function public.carcare_release_files(text, text[]) to service_role;
grant execute on function public.carcare_stored_files(text, text) to service_role;
grant execute on function public.carcare_stale_reservations(text, integer) to service_role;
