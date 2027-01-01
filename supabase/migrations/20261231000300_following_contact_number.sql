-- list_family also returns the contact number of a traveller I follow (their
-- emergency number stays private). It is gone as soon as the link is removed.
-- Needs 20261231000200 (photo_path).

create or replace function public.list_family()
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
         p.full_name, l.relation, l.created_at, p.contact_phone, null, p.photo_path
    from public.family_links l
    join public.profiles p on p.id = l.traveller_id
   where l.guardian_id = auth.uid() and l.revoked_at is null
  order by 7
$$;

revoke execute on function public.list_family() from public, anon;
grant execute on function public.list_family() to authenticated;

-- PostgREST caches the schema.
notify pgrst, 'reload schema';
