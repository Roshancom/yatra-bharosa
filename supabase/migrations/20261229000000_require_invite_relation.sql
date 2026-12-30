-- Name and relation are both required when creating a family invite.
--
-- Enforced in create_family_invite, the only way clients can create invites
-- (they have no insert or update privilege on family_invites). There is
-- deliberately no NOT NULL or CHECK on the table: invites and links created
-- before this rule may have no relation, and even a NOT VALID check would
-- reject accepting or revoking them, because those update the row.
--
-- The signature is unchanged, so existing grants stay in place. p_relation
-- keeps its default because `create or replace` cannot remove one; leaving it
-- out now raises YB_INVALID_RELATION.

create or replace function public.create_family_invite(p_label text, p_relation text default null)
returns table (id uuid, code text, expires_at timestamptz)
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  -- Trims every kind of white space, so tabs or newlines also count as empty.
  v_label text := regexp_replace(coalesce(p_label, ''), '^\s+|\s+$', '', 'g');
  v_relation text := regexp_replace(coalesce(p_relation, ''), '^\s+|\s+$', '', 'g');
  -- 32 symbols without 0/O/1/I to avoid misreading.
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_bytes bytea;
  v_code text := '';
  v_id uuid;
  v_expires timestamptz := now() + interval '48 hours';
begin
  if v_uid is null then
    raise exception 'YB_NOT_AUTHENTICATED: sign in first';
  end if;
  if char_length(v_label) not between 1 and 60 then
    raise exception 'YB_INVALID_LABEL: name must be 1-60 characters';
  end if;
  if char_length(v_relation) not between 1 and 40 then
    raise exception 'YB_INVALID_RELATION: relation must be 1-40 characters';
  end if;
  if (select count(*) from public.family_invites i
      where i.inviter_id = v_uid and i.accepted_at is null
        and i.revoked_at is null and i.expires_at > now()) >= 10 then
    raise exception 'YB_TOO_MANY_INVITES: revoke an open invite first';
  end if;

  -- 10 symbols x 5 bits = 50 random bits from the fully random bytes of two
  -- v4 UUIDs (gen_random_uuid uses the server's strong random source).
  v_bytes := substring(uuid_send(gen_random_uuid()) from 1 for 6)
          || substring(uuid_send(gen_random_uuid()) from 11 for 4);
  for i in 0..9 loop
    v_code := v_code || substr(v_alphabet, (get_byte(v_bytes, i) % 32) + 1, 1);
  end loop;

  insert into public.family_invites (inviter_id, code_hash, invitee_label, relation, expires_at)
  values (v_uid, sha256(convert_to(v_code, 'UTF8')), v_label,
          v_relation, v_expires)
  returning family_invites.id into v_id;

  return query select v_id, substr(v_code, 1, 5) || '-' || substr(v_code, 6, 5), v_expires;
end
$$;
