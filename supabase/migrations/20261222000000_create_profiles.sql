-- Phase P3: user profiles (one row per auth user).
--
-- Security model
--   * RLS is enabled and forced; only the signed-in owner can read, create
--     or update their own row. There is no delete policy: rows are removed by
--     the `on delete cascade` when the auth user is deleted.
--   * `anon` has no access at all.
--   * `phone_e164` is the OTP-verified phone copied from auth.users by
--     triggers. Clients cannot write it (no column privilege), so another
--     person's number cannot be claimed. `contact_phone` is the unverified
--     number the user typed for their family to see.

create table public.profiles (
  id                      uuid primary key references auth.users (id) on delete cascade,
  full_name               text not null
                            check (char_length(btrim(full_name)) between 1 and 100),
  phone_e164              text unique
                            check (phone_e164 ~ '^\+[1-9][0-9]{6,14}$'),
  contact_phone           text
                            check (contact_phone ~ '^\+[1-9][0-9]{6,14}$'),
  city                    text
                            check (char_length(btrim(city)) between 1 and 80),
  emergency_contact_phone text
                            check (emergency_contact_phone ~ '^\+[1-9][0-9]{6,14}$'),
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now()
);

comment on table public.profiles is
  'One profile per auth user. phone_e164 is server-managed (verified phone).';
comment on column public.profiles.phone_e164 is
  'OTP-verified phone copied from auth.users. Never client-writable.';
comment on column public.profiles.contact_phone is
  'Unverified phone entered by the user; display only.';

-- ---------------------------------------------------------------- triggers

-- Normalises auth.users.phone (stored without "+") to E.164, or null.
create function public.to_e164(p_phone text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_phone is null or p_phone = '' then null
    when ('+' || p_phone) ~ '^\+[1-9][0-9]{6,14}$' then '+' || p_phone
    else null
  end
$$;

-- Fills phone_e164 on insert and maintains updated_at.
create function public.profiles_before_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    select public.to_e164(u.phone)
      into new.phone_e164
      from auth.users u
     where u.id = new.id;
  end if;
  new.updated_at := now();
  return new;
end
$$;

create trigger profiles_before_write
  before insert or update on public.profiles
  for each row execute function public.profiles_before_write();

-- Keeps phone_e164 in step when a user verifies or changes their phone.
create function public.sync_profile_phone()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.profiles
     set phone_e164 = public.to_e164(new.phone)
   where id = new.id
     and phone_e164 is distinct from public.to_e164(new.phone);
  return new;
exception
  -- Another profile already owns this number: never block sign-in for it.
  when unique_violation then
    return new;
end
$$;

create trigger on_auth_user_phone_change
  after insert or update of phone on auth.users
  for each row execute function public.sync_profile_phone();

-- Trigger functions are never called directly.
revoke execute on function public.profiles_before_write() from public, anon, authenticated;
revoke execute on function public.sync_profile_phone() from public, anon, authenticated;

-- --------------------------------------------------------------------- RLS

alter table public.profiles enable row level security;
alter table public.profiles force row level security;

create policy profiles_select_own on public.profiles
  for select to authenticated
  using (id = (select auth.uid()));

create policy profiles_insert_own on public.profiles
  for insert to authenticated
  with check (id = (select auth.uid()));

create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- ------------------------------------------------------------- privileges

revoke all on public.profiles from public, anon, authenticated;
grant select on public.profiles to authenticated;
grant insert (id, full_name, contact_phone, city, emergency_contact_phone)
  on public.profiles to authenticated;
grant update (full_name, contact_phone, city, emergency_contact_phone)
  on public.profiles to authenticated;
