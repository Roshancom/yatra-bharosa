-- Profile photos: a private Storage bucket, plus the file path in profiles.
--
-- Files: <user id>/<photo id>.jpg (at most 1024x1024) and
-- <user id>/<photo id>_thumb.jpg (256x256). Every new photo gets a new name,
-- so a path never changes its content and phones can cache it.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-photos', 'profile-photos', false, 2097152, array['image/jpeg']);

-- Only the path, never the image. It must point into the owner's own folder.
alter table public.profiles add column photo_path text
  constraint profiles_photo_path_own
  check (photo_path ~ ('^' || id::text || '/[0-9a-f-]{36}\.jpg$'));
grant insert (photo_path), update (photo_path) on public.profiles to authenticated;

-- Only the owner adds and deletes files, only in their own folder. There is
-- no update policy: a file is never overwritten.
create policy "owner uploads profile photo" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "owner deletes profile photo" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- The owner, and people joined to the owner by an active family link (either
-- side). family_links RLS already limits the subquery to the caller's links.
create policy "owner and family view profile photo" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'profile-photos'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or exists (
        select 1 from public.family_links l
        where l.revoked_at is null
          and (
            (l.traveller_id = (select auth.uid())
             and l.guardian_id::text = (storage.foldername(name))[1])
            or (l.guardian_id = (select auth.uid())
                and l.traveller_id::text = (storage.foldername(name))[1])
          )
      )
    )
  );

-- list_family also returns the photo path, to both sides of a link.
-- `create or replace` cannot add result columns.
drop function public.list_family();

create function public.list_family()
returns table (link_id uuid, role text, other_id uuid, other_name text,
               label text, relation text, created_at timestamptz,
               contact_phone text, emergency_phone text, photo_path text)
language sql
stable
security definer
set search_path = ''
as $$
  -- People who can follow my trips when I share them.
  select l.id, 'guardian', l.guardian_id, coalesce(p.full_name, l.guardian_label),
         l.guardian_label, l.relation, l.created_at,
         p.contact_phone, p.emergency_contact_phone, p.photo_path
    from public.family_links l
    left join public.profiles p on p.id = l.guardian_id
   where l.traveller_id = auth.uid() and l.revoked_at is null
  union all
  -- Travellers I follow.
  select l.id, 'traveller', l.traveller_id, p.full_name,
         p.full_name, l.relation, l.created_at, null, null, p.photo_path
    from public.family_links l
    join public.profiles p on p.id = l.traveller_id
   where l.guardian_id = auth.uid() and l.revoked_at is null
  order by 7
$$;

revoke execute on function public.list_family() from public, anon;
grant execute on function public.list_family() to authenticated;

-- PostgREST caches the schema.
notify pgrst, 'reload schema';
