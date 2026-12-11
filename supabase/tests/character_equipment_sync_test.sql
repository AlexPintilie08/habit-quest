-- Teste sintetice de RPC, ownership și idempotency; rollback-ul elimină toate fixture-urile.
begin;

insert into auth.users (
    id, aud, role, email, raw_app_meta_data, raw_user_meta_data,
    created_at, updated_at, is_sso_user, is_anonymous
)
values
    ('a9000000-0000-4000-8000-000000000009', 'authenticated', 'authenticated',
     'character-sync-a@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false),
    ('aa000000-0000-4000-8000-00000000000a', 'authenticated', 'authenticated',
     'character-sync-b@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false);

-- Inventarul de test este pregătit de rolul fixture, nu de clientul autentificat.
insert into public.cosmetic_inventory (user_id, item_code, grant_source)
values ('a9000000-0000-4000-8000-000000000009', 'sabie_fier', 'starter');

do $$
begin
    if (select count(*) from public.cosmetic_inventory
        where user_id = 'a9000000-0000-4000-8000-000000000009'
          and item_code = 'corp_aventurier') <> 1 then
        raise exception 'Triggerul trebuie să acorde o singură dată obiectul starter.';
    end if;

    insert into public.cosmetic_inventory (user_id, item_code, grant_source)
    values ('a9000000-0000-4000-8000-000000000009', 'corp_aventurier', 'starter')
    on conflict (user_id, item_code) do nothing;

    if (select count(*) from public.cosmetic_inventory
        where user_id = 'a9000000-0000-4000-8000-000000000009'
          and item_code = 'corp_aventurier') <> 1 then
        raise exception 'Acordarea repetată a obiectului starter trebuie să fie idempotentă.';
    end if;

    if not exists (
        select 1 from pg_catalog.pg_constraint
        where conname = 'character_equipment_owned_item_fk'
          and conrelid = 'public.character_equipment'::regclass
          and confrelid = 'public.cosmetic_inventory'::regclass
    ) then
        raise exception 'Constrângerea de ownership trebuie păstrată.';
    end if;

    if has_table_privilege('authenticated', 'public.character_equipment', 'INSERT')
       or has_table_privilege('authenticated', 'public.character_equipment', 'UPDATE')
       or has_table_privilege('authenticated', 'public.characters', 'UPDATE') then
        raise exception 'Scrierile clientului trebuie să treacă prin RPC.';
    end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub', 'a9000000-0000-4000-8000-000000000009', true);

do $$
declare
    v_user_id constant uuid := 'a9000000-0000-4000-8000-000000000009';
    v_operation uuid := 'ab000000-0000-4000-8000-00000000000b';
    v_result jsonb;
    v_retry jsonb;
    v_revision bigint;
    v_name text;
    v_palette jsonb;
    v_equipment_code text;
    v_deleted_at timestamptz;
begin
    v_result := public.apply_profile_sync_batch(
        v_operation,
        '[{"type":"character","key":"a9000000-0000-4000-8000-000000000009","base_revision":0,"data":{"display_name":"Erou de test","character_class":"razboinic","gender":"masculin","appearance":{"id":"erou_principal","trasaturi":{"inaltime":1},"aspect":{"nuantaPar":"castaniu","nuantaLama":"otel"}},"palette":{}}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '1' then
        raise exception 'Crearea personajului trebuie să pornească de la revizia 1: %', v_result;
    end if;

    v_retry := public.apply_profile_sync_batch(
        v_operation,
        '[{"type":"character","key":"a9000000-0000-4000-8000-000000000009","base_revision":0,"data":{"display_name":"Erou de test","character_class":"razboinic","gender":"masculin","appearance":{"id":"erou_principal","trasaturi":{"inaltime":1},"aspect":{"nuantaPar":"castaniu","nuantaLama":"otel"}},"palette":{}}}]'::jsonb
    );
    if v_retry is distinct from v_result then
        raise exception 'Reîncercarea aceluiași operation_id trebuie să returneze rezultatul salvat.';
    end if;

    v_result := public.apply_profile_sync_batch(
        'ac000000-0000-4000-8000-00000000000c',
        '[{"type":"character","key":"a9000000-0000-4000-8000-000000000009","base_revision":1,"data":{"display_name":"Erou redenumit"}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '2' then
        raise exception 'Patch-ul de nume trebuie să avanseze revizia.';
    end if;
    select display_name, palette into v_name, v_palette
    from public.characters where user_id = v_user_id;
    if v_name <> 'Erou redenumit' or v_palette <> '{}'::jsonb then
        raise exception 'Patch-ul de nume a suprascris câmpurile independente.';
    end if;

    v_result := public.apply_profile_sync_batch(
        'ad000000-0000-4000-8000-00000000000d',
        '[{"type":"character","key":"a9000000-0000-4000-8000-000000000009","base_revision":1,"data":{"palette":{"primara":"AABBCC"}}}]'::jsonb
    );
    if v_result #>> '{conflicts,0,type}' is distinct from 'character' then
        raise exception 'Revizia depășită trebuie raportată ca un conflict.';
    end if;

    v_result := public.apply_profile_sync_batch(
        'ae000000-0000-4000-8000-00000000000e',
        '[{"type":"character","key":"a9000000-0000-4000-8000-000000000009","base_revision":2,"data":{"palette":{"primara":"AABBCC"}}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '3' then
        raise exception 'Patch-ul de paletă rebazat trebuie să se aplice.';
    end if;

    v_result := public.apply_profile_sync_batch(
        'af000000-0000-4000-8000-00000000000f',
        '[{"type":"equipment","key":"armaPrincipala","base_revision":0,"data":{"item_code":"sabie_fier","equipped":true}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '1' then
        raise exception 'Un obiect deținut trebuie să poată fi echipat.';
    end if;

    v_retry := public.apply_profile_sync_batch(
        'af000000-0000-4000-8000-00000000000f',
        '[{"type":"equipment","key":"armaPrincipala","base_revision":0,"data":{"item_code":"sabie_fier","equipped":true}}]'::jsonb
    );
    if v_retry #>> '{applied,0,revision}' is distinct from '1' then
        raise exception 'Echiparea repetată cu același operation_id trebuie să fie idempotentă.';
    end if;

    begin
        perform public.apply_profile_sync_batch(
            'b0000000-0000-4000-8000-000000000010',
            '[{"type":"equipment","key":"armaPrincipala","base_revision":1,"data":{"item_code":"sabie_bronz","equipped":true}}]'::jsonb
        );
        raise exception 'Clientul a echipat un obiect care nu este în inventar.';
    exception when foreign_key_violation then
        null;
    end;

    v_result := public.apply_profile_sync_batch(
        'b1000000-0000-4000-8000-000000000011',
        '[{"type":"equipment","key":"armaPrincipala","base_revision":1,"data":{"equipped":false}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '2' then
        raise exception 'Dezechiparea trebuie să păstreze tombstone-ul și revizia.';
    end if;
    select item_code, deleted_at, revision
      into v_equipment_code, v_deleted_at, v_revision
    from public.character_equipment
    where user_id = v_user_id and slot = 'armaPrincipala';
    if v_equipment_code is not null or v_deleted_at is null or v_revision <> 2 then
        raise exception 'Tombstone-ul slotului nu a fost păstrat corect.';
    end if;

    begin
        perform public.apply_profile_sync_batch(
            'b2000000-0000-4000-8000-000000000012',
            '[{"type":"character","key":"aa000000-0000-4000-8000-00000000000a","base_revision":0,"data":{"display_name":"Scriere izolată"}}]'::jsonb
        );
        raise exception 'Un cont nu poate sincroniza personajul altui cont.';
    exception when insufficient_privilege then
        null;
    end;
end;
$$;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', 'aa000000-0000-4000-8000-00000000000a', true);

do $$
begin
    if exists (
        select 1 from public.characters
        where user_id = 'a9000000-0000-4000-8000-000000000009'
    ) or exists (
        select 1 from public.character_equipment
        where user_id = 'a9000000-0000-4000-8000-000000000009'
    ) then
        raise exception 'RLS a expus personajul altui cont.';
    end if;
end;
$$;

reset role;
rollback;

select 'Character/equipment sync passed; synthetic fixtures rolled back' as result;
