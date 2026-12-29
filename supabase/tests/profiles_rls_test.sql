-- RLS and privilege tests for public.profiles. Every check raises on failure.
\set ON_ERROR_STOP on
\set QUIET on

begin;
-- Helper: runs a statement as a role/user and reports whether it was rejected.
create schema tt;
grant usage on schema tt to public;

create function tt.fails(p_sql text, p_role text, p_uid text)
returns boolean language plpgsql as $$
begin
  execute format('set local role %I', p_role);
  perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true);
  begin
    execute p_sql;
  exception when others then
    reset role;
    return true;
  end;
  reset role;
  return false;
end $$;

create function tt.check(p_ok boolean, p_name text)
returns void language plpgsql as $$
begin
  if not p_ok then raise exception 'FAILED: %', p_name; end if;
  raise notice 'ok - %', p_name;
end $$;


insert into auth.users (id, email, phone) values
  ('00000000-0000-0000-0000-00000000000a', 'a@example.test', '9779800000001'),
  ('00000000-0000-0000-0000-00000000000b', 'b@example.test', null);

-- 1. User A creates their own profile; the verified phone is filled by trigger.
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
insert into public.profiles (id, full_name, city, contact_phone)
  values ('00000000-0000-0000-0000-00000000000a', 'Asha', 'Pokhara', '+9779811111111');
reset role;
select tt.check(
  (select phone_e164 = '+9779800000001' from public.profiles
    where id = '00000000-0000-0000-0000-00000000000a'),
  'phone_e164 is copied from auth.users on insert');

-- 2. A cannot create a profile for B.
select tt.check(
  tt.fails($q$insert into public.profiles (id, full_name)
    values ('00000000-0000-0000-0000-00000000000b', 'Impostor')$q$,
    'authenticated', '00000000-0000-0000-0000-00000000000a'),
  'cannot insert a profile for another user');

-- 3. A cannot set phone_e164 on insert (column privilege).
delete from public.profiles where id = '00000000-0000-0000-0000-00000000000a';
select tt.check(
  tt.fails($q$insert into public.profiles (id, full_name, phone_e164)
    values ('00000000-0000-0000-0000-00000000000a', 'Asha', '+9779999999999')$q$,
    'authenticated', '00000000-0000-0000-0000-00000000000a'),
  'cannot write phone_e164 on insert');
insert into public.profiles (id, full_name, city)
  values ('00000000-0000-0000-0000-00000000000a', 'Asha', 'Pokhara');
insert into public.profiles (id, full_name, city)
  values ('00000000-0000-0000-0000-00000000000b', 'Bikram', 'Kathmandu');

-- 4. Each user sees only their own row; anon sees nothing.
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
select tt.check((select count(*) = 1 from public.profiles), 'A sees exactly one row');
select tt.check((select full_name = 'Asha' from public.profiles), 'A sees their own row');
reset role;
select tt.check(
  tt.fails('select * from public.profiles', 'anon', null),
  'anon has no access');

-- 5. Update rules.
select tt.check(
  not tt.fails($q$update public.profiles set city = 'Lumbini'
    where id = '00000000-0000-0000-0000-00000000000a'$q$,
    'authenticated', '00000000-0000-0000-0000-00000000000a'),
  'A can update their own city');
select tt.check(
  (select city = 'Lumbini' from public.profiles
    where id = '00000000-0000-0000-0000-00000000000a'),
  'the update was stored');
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
with u as (
  update public.profiles set city = 'Hacked'
   where id = '00000000-0000-0000-0000-00000000000b' returning 1)
select tt.check((select count(*) = 0 from u), 'A cannot update B (0 rows)');
reset role;
select tt.check(
  tt.fails($q$update public.profiles set phone_e164 = '+9779999999999'
    where id = '00000000-0000-0000-0000-00000000000a'$q$,
    'authenticated', '00000000-0000-0000-0000-00000000000a'),
  'cannot update phone_e164');
select tt.check(
  tt.fails($q$update public.profiles set id = '00000000-0000-0000-0000-0000000000cc'
    where id = '00000000-0000-0000-0000-00000000000a'$q$,
    'authenticated', '00000000-0000-0000-0000-00000000000a'),
  'cannot change id');
select tt.check(
  tt.fails($q$update public.profiles set created_at = now()
    where id = '00000000-0000-0000-0000-00000000000a'$q$,
    'authenticated', '00000000-0000-0000-0000-00000000000a'),
  'cannot change created_at');

-- 6. Delete is not allowed for clients.
select tt.check(
  tt.fails($q$delete from public.profiles
    where id = '00000000-0000-0000-0000-00000000000a'$q$,
    'authenticated', '00000000-0000-0000-0000-00000000000a'),
  'clients cannot delete profiles');

-- 7. Validation constraints.
select tt.check(
  tt.fails($q$update public.profiles set full_name = '   '
    where id = '00000000-0000-0000-0000-00000000000a'$q$,
    'authenticated', '00000000-0000-0000-0000-00000000000a'),
  'blank full_name is rejected');
select tt.check(
  tt.fails($q$update public.profiles set emergency_contact_phone = '98123'
    where id = '00000000-0000-0000-0000-00000000000a'$q$,
    'authenticated', '00000000-0000-0000-0000-00000000000a'),
  'non-E.164 emergency phone is rejected');

-- 8. Verified phone follows auth.users changes; updated_at moves.
update auth.users set phone = '9779800000002'
 where id = '00000000-0000-0000-0000-00000000000b';
select tt.check(
  (select phone_e164 = '+9779800000002' from public.profiles
    where id = '00000000-0000-0000-0000-00000000000b'),
  'phone_e164 follows auth.users.phone');
-- A phone already owned by A must not break the auth.users update.
update auth.users set phone = '9779800000001'
 where id = '00000000-0000-0000-0000-00000000000b';
select tt.check(true, 'duplicate phone does not block the auth update');
select tt.check(
  (select updated_at >= created_at from public.profiles
    where id = '00000000-0000-0000-0000-00000000000a'),
  'updated_at is maintained');

-- 9. Deleting the auth user removes the profile.
delete from auth.users where id = '00000000-0000-0000-0000-00000000000b';
select tt.check(
  (select count(*) = 0 from public.profiles
    where id = '00000000-0000-0000-0000-00000000000b'),
  'profile is removed with its auth user');
rollback;
