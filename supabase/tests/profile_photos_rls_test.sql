-- Profile photos: Y = owner, S = their guardian, X = stranger.
\set ON_ERROR_STOP on
\set QUIET on

begin;
create schema tt;
grant usage on schema tt to public;

-- Runs p_sql as p_uid (anon when null): rows affected, or -1 when refused.
create function tt.run(p_sql text, p_uid text) returns integer language plpgsql as $$
declare n integer;
begin
  if p_uid is null then set local role anon; else set local role authenticated; end if;
  perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true);
  begin
    execute p_sql;
    get diagnostics n = row_count;
  exception when insufficient_privilege or check_violation then
    n := -1;
  end;
  reset role;
  return n;
end $$;
create function tt.check(p_ok boolean, p_name text) returns void language plpgsql as $$
begin
  if not coalesce(p_ok, false) then raise exception 'FAILED: %', p_name; end if;
  raise notice 'ok - %', p_name;
end $$;

\set Y '''00000000-0000-0000-0000-0000000000b1'''
\set S '''00000000-0000-0000-0000-0000000000b2'''
\set X '''00000000-0000-0000-0000-0000000000b3'''
insert into auth.users (id) select u::uuid from unnest(array[:Y, :S, :X]) u;
insert into public.profiles (id, full_name) select u::uuid, 'User' from unnest(array[:Y, :S, :X]) u;
insert into public.family_links (id, traveller_id, guardian_id, guardian_label)
  values ('00000000-0000-0000-0000-0000000000d1', :Y, :S, 'Mother');

create function tt.put(p_owner text) returns text language sql as $$
  select format('insert into storage.objects (bucket_id, name) values (''profile-photos'', %L)',
    p_owner || '/01900000-0000-7000-8000-000000000001.jpg')
$$;
create function tt.path(p_owner text) returns text language sql as $$
  select format('update public.profiles set photo_path = %L where id = auth.uid()',
    p_owner || '/01900000-0000-7000-8000-000000000001.jpg')
$$;
\set VIEW '''select 1 from storage.objects'''
\set DEL '''delete from storage.objects'''

select tt.check((select not public from storage.buckets where id = 'profile-photos'), 'the bucket is private');
select tt.check(tt.run(tt.put(:Y), :Y) = 1, 'the owner uploads to their folder');
select tt.check(tt.run(tt.put(:Y), :S) = -1, 'family cannot upload to the owner''s folder');
select tt.check(tt.run(tt.put(:Y), null) = -1, 'anonymous users cannot upload');
select tt.check(tt.run(:VIEW, :Y) = 1, 'the owner sees the photo');
select tt.check(tt.run(:VIEW, :S) = 1, 'connected family sees the photo');
select tt.check(tt.run(:VIEW, :X) = 0, 'a stranger does not');
select tt.check(tt.run(:VIEW, null) = 0, 'an anonymous user does not');
select tt.check(tt.run(tt.put(:S), :S) = 1 and tt.run(:VIEW, :Y) = 2, 'the link works in both directions');
select tt.check(tt.run('update storage.objects set name = name', :Y) = 0, 'a file cannot be overwritten');
select tt.check(tt.run('delete from storage.objects where name like ' || quote_literal('%b1/%'), :S) = 0,
  'family cannot delete the owner''s photo');
select tt.check(tt.run(:DEL, :X) = 0, 'a stranger cannot delete it');

select tt.check(tt.run(tt.path(:Y), :Y) = 1, 'the owner saves the path');
select tt.check(tt.run(tt.path(:Y), :S) = -1, 'a path into someone else''s folder is refused');
select tt.check(tt.run('select 1 from public.list_family() where photo_path is not null', :S) = 1,
  'family gets the path');
select tt.check(tt.run('select 1 from public.list_family()', :X) = 0, 'a stranger does not get it');

select tt.run('select public.remove_family_link(''00000000-0000-0000-0000-0000000000d1'')', :Y);
select tt.check(tt.run('select 1 from storage.objects where name like ' || quote_literal('%b1/%'), :S) = 0,
  'a removed family member no longer sees the photo');
select tt.check(tt.run(:DEL, :Y) = 1, 'the owner deletes their photo, and only theirs');
rollback;
