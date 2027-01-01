-- A traveller can call the family members who follow their trips.
--
-- list_family also returns the contact and emergency numbers a guardian typed
-- in their own profile, to the travellers they accepted an invite from. Not
-- the other way round: a guardian gets no numbers of the traveller. The
-- numbers stop being readable when the family link is removed. RLS on
-- profiles stays owner-only.

-- `create or replace` cannot add result columns.
drop function public.list_family();

create function public.list_family()
returns table (link_id uuid, role text, other_id uuid, other_name text,
               label text, relation text, created_at timestamptz,
               contact_phone text, emergency_phone text)
language sql
stable
security definer
set search_path = ''
as $$
  -- People who can follow my trips when I share them.
  select l.id, 'guardian', l.guardian_id, coalesce(p.full_name, l.guardian_label),
         l.guardian_label, l.relation, l.created_at,
         p.contact_phone, p.emergency_contact_phone
    from public.family_links l
    left join public.profiles p on p.id = l.guardian_id
   where l.traveller_id = auth.uid() and l.revoked_at is null
  union all
  -- Travellers I follow.
  select l.id, 'traveller', l.traveller_id, p.full_name,
         p.full_name, l.relation, l.created_at, null, null
    from public.family_links l
    join public.profiles p on p.id = l.traveller_id
   where l.guardian_id = auth.uid() and l.revoked_at is null
  order by 7
$$;

revoke execute on function public.list_family() from public, anon;
grant execute on function public.list_family() to authenticated;

-- PostgREST caches function signatures.
notify pgrst, 'reload schema';
