-- Păstrează revizia slotului la dezechipare și aplică modificările prin RPC-ul idempotent existent.
alter table public.character_equipment
    alter column item_code drop not null,
    add column deleted_at timestamptz,
    add constraint character_equipment_tombstone_state_check
        check ((item_code is null) = (deleted_at is not null));

-- Clientul citește inventarul; echiparea trece prin RPC, FK-ul de ownership rămâne activ.
revoke insert, update, delete on public.characters, public.character_equipment from authenticated;

create or replace function public.apply_profile_sync_batch(p_operation_id uuid, p_operations jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_user_id uuid := auth.uid();
    v_saved_result jsonb;
    v_result jsonb;
    v_applied jsonb := '[]'::jsonb;
    v_conflicts jsonb := '[]'::jsonb;
    v_operation jsonb;
    v_data jsonb;
    v_type text;
    v_key text;
    v_base_revision bigint;
    v_new_revision bigint;
    v_display_name text;
    v_character_class text;
    v_gender text;
    v_slot text;
    v_item_code text;
    v_equipped boolean;
begin
    if v_user_id is null then
        raise exception 'Autentificarea este necesară pentru sincronizare.'
            using errcode = '42501';
    end if;

    if p_operation_id is null
       or p_operations is null
       or pg_catalog.jsonb_typeof(p_operations) <> 'array'
       or pg_catalog.jsonb_array_length(p_operations) > 20 then
        raise exception 'Lotul de profil nu este valid.'
            using errcode = '22023';
    end if;

    perform pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended(v_user_id::text || ':' || p_operation_id::text, 0)
    );

    select receipt.result into v_saved_result
    from public.sync_batch_receipts as receipt
    where receipt.user_id = v_user_id
      and receipt.operation_id = p_operation_id;

    if found then
        return v_saved_result;
    end if;

    insert into public.sync_batch_receipts (user_id, operation_id)
    values (v_user_id, p_operation_id);

    for v_operation in
        select item.value from pg_catalog.jsonb_array_elements(p_operations) as item(value)
    loop
        if pg_catalog.jsonb_typeof(v_operation) <> 'object'
           or pg_catalog.jsonb_typeof(v_operation -> 'data') <> 'object' then
            raise exception 'Operația de profil nu este validă.'
                using errcode = '22023';
        end if;

        v_data := v_operation -> 'data';
        v_type := v_operation ->> 'type';
        v_key := nullif(pg_catalog.btrim(v_operation ->> 'key'), '');
        v_base_revision := coalesce((v_operation ->> 'base_revision')::bigint, 0);
        v_new_revision := null;

        if v_base_revision < 0 then
            raise exception 'Revizia operației nu este validă.'
                using errcode = '22023';
        end if;

        if v_type in ('profile', 'preferences', 'character') then
            if v_key is distinct from v_user_id::text then
                raise exception 'Identitatea profilului nu este validă.'
                    using errcode = '42501';
            end if;
        elsif v_type = 'equipment' then
            if v_key is null or v_key not in (
                'corp', 'par', 'casca', 'armura', 'manusi', 'pantaloni',
                'incaltaminte', 'mantie', 'armaPrincipala', 'armaSecundara', 'accesoriu'
            ) then
                raise exception 'Slotul de echipament nu este valid.'
                    using errcode = '22023';
            end if;
        else
            raise exception 'Tip de operație de profil neacceptat.'
                using errcode = '22023';
        end if;

        if v_type = 'profile' then
            if not (v_data ? 'display_name')
               or (v_data -> 'display_name' <> 'null'::jsonb
                   and pg_catalog.jsonb_typeof(v_data -> 'display_name') <> 'string') then
                raise exception 'Numele profilului nu este valid.'
                    using errcode = '22023';
            end if;
            v_display_name := nullif(pg_catalog.btrim(v_data ->> 'display_name'), '');

            insert into public.profiles (user_id, display_name)
            values (v_user_id, v_display_name)
            on conflict (user_id) do update set
                display_name = excluded.display_name
            where public.profiles.revision = v_base_revision
            returning revision into v_new_revision;

        elsif v_type = 'preferences' then
            if not (v_data ?| array[
                'theme', 'appearance_mode', 'accent', 'sounds_enabled',
                'haptics_enabled', 'animations_enabled',
                'daily_reminder_enabled', 'daily_reminder_minute'
            ]) then
                raise exception 'Patch-ul de preferințe este gol.'
                    using errcode = '22023';
            end if;

            insert into public.profile_preferences (
                user_id, theme, appearance_mode, accent, sounds_enabled,
                haptics_enabled, animations_enabled, daily_reminder_enabled,
                daily_reminder_minute
            ) values (
                v_user_id,
                case when v_data ? 'theme' then v_data ->> 'theme' else 'cloud' end,
                case when v_data ? 'appearance_mode' then v_data ->> 'appearance_mode' else 'system' end,
                case when v_data ? 'accent' then v_data ->> 'accent' else 'automat' end,
                case when v_data ? 'sounds_enabled' then (v_data ->> 'sounds_enabled')::boolean else true end,
                case when v_data ? 'haptics_enabled' then (v_data ->> 'haptics_enabled')::boolean else true end,
                case when v_data ? 'animations_enabled' then (v_data ->> 'animations_enabled')::boolean else true end,
                case when v_data ? 'daily_reminder_enabled' then (v_data ->> 'daily_reminder_enabled')::boolean else false end,
                case when v_data ? 'daily_reminder_minute' then (v_data ->> 'daily_reminder_minute')::smallint else 1200 end
            )
            on conflict (user_id) do update set
                theme = case when v_data ? 'theme' then v_data ->> 'theme' else public.profile_preferences.theme end,
                appearance_mode = case when v_data ? 'appearance_mode' then v_data ->> 'appearance_mode' else public.profile_preferences.appearance_mode end,
                accent = case when v_data ? 'accent' then v_data ->> 'accent' else public.profile_preferences.accent end,
                sounds_enabled = case when v_data ? 'sounds_enabled' then (v_data ->> 'sounds_enabled')::boolean else public.profile_preferences.sounds_enabled end,
                haptics_enabled = case when v_data ? 'haptics_enabled' then (v_data ->> 'haptics_enabled')::boolean else public.profile_preferences.haptics_enabled end,
                animations_enabled = case when v_data ? 'animations_enabled' then (v_data ->> 'animations_enabled')::boolean else public.profile_preferences.animations_enabled end,
                daily_reminder_enabled = case when v_data ? 'daily_reminder_enabled' then (v_data ->> 'daily_reminder_enabled')::boolean else public.profile_preferences.daily_reminder_enabled end,
                daily_reminder_minute = case when v_data ? 'daily_reminder_minute' then (v_data ->> 'daily_reminder_minute')::smallint else public.profile_preferences.daily_reminder_minute end
            where public.profile_preferences.revision = v_base_revision
            returning revision into v_new_revision;

        elsif v_type = 'character' then
            if (v_data ? 'display_name'
                and v_data -> 'display_name' <> 'null'::jsonb
                and pg_catalog.jsonb_typeof(v_data -> 'display_name') <> 'string')
               or (v_data ? 'character_class'
                   and pg_catalog.jsonb_typeof(v_data -> 'character_class') <> 'string')
               or (v_data ? 'gender'
                   and pg_catalog.jsonb_typeof(v_data -> 'gender') <> 'string')
               or (v_data ? 'appearance'
                   and pg_catalog.jsonb_typeof(v_data -> 'appearance') <> 'object')
               or (v_data ? 'palette'
                   and pg_catalog.jsonb_typeof(v_data -> 'palette') <> 'object') then
                raise exception 'Datele personajului nu sunt valide.'
                    using errcode = '22023';
            end if;

            if v_data ? 'character_class'
               and v_data ->> 'character_class' not in ('razboinic', 'mag', 'arcas', 'paladin') then
                raise exception 'Clasa personajului nu este validă.'
                    using errcode = '22023';
            end if;
            if v_data ? 'gender'
               and v_data ->> 'gender' not in ('masculin', 'feminin') then
                raise exception 'Genul personajului nu este valid.'
                    using errcode = '22023';
            end if;
            if not (v_data ?| array['display_name', 'character_class', 'gender', 'appearance', 'palette']) then
                raise exception 'Patch-ul personajului este gol.'
                    using errcode = '22023';
            end if;

            if not exists (
                select 1 from public.characters as character
                where character.user_id = v_user_id
            ) and not (v_data ?& array['display_name', 'character_class', 'gender', 'appearance', 'palette']) then
                raise exception 'Crearea personajului necesită configurația completă.'
                    using errcode = '22023';
            end if;

            insert into public.characters (
                user_id, display_name, character_class, gender, appearance, palette
            ) values (
                v_user_id,
                coalesce(v_data ->> 'display_name', 'Aventurier'),
                coalesce(v_data ->> 'character_class', 'razboinic'),
                coalesce(v_data ->> 'gender', 'masculin'),
                coalesce(v_data -> 'appearance', '{}'::jsonb),
                coalesce(v_data -> 'palette', '{}'::jsonb)
            )
            on conflict (user_id) do update set
                display_name = case when v_data ? 'display_name' then v_data ->> 'display_name' else public.characters.display_name end,
                character_class = case when v_data ? 'character_class' then v_data ->> 'character_class' else public.characters.character_class end,
                gender = case when v_data ? 'gender' then v_data ->> 'gender' else public.characters.gender end,
                appearance = public.characters.appearance || case when v_data ? 'appearance' then v_data -> 'appearance' else '{}'::jsonb end,
                palette = case when v_data ? 'palette' then v_data -> 'palette' else public.characters.palette end
            where public.characters.revision = v_base_revision
            returning revision into v_new_revision;

        elsif v_type = 'equipment' then
            if not (v_data ? 'equipped')
               or pg_catalog.jsonb_typeof(v_data -> 'equipped') <> 'boolean' then
                raise exception 'Starea echipamentului nu este validă.'
                    using errcode = '22023';
            end if;
            v_equipped := (v_data ->> 'equipped')::boolean;

            if v_equipped then
                if pg_catalog.jsonb_typeof(v_data -> 'item_code') <> 'string' then
                    raise exception 'Codul obiectului nu este valid.'
                        using errcode = '22023';
                end if;
                v_item_code := v_data ->> 'item_code';

                if not exists (
                    select 1 from public.cosmetic_catalog as catalog
                    where catalog.item_code = v_item_code
                      and catalog.slot = v_key
                      and catalog.is_available
                ) then
                    raise exception 'Obiectul nu este disponibil pentru acest slot.'
                        using errcode = '23514';
                end if;

                insert into public.character_equipment (user_id, slot, item_code, deleted_at)
                values (v_user_id, v_key, v_item_code, null)
                on conflict (user_id, slot) do update set
                    item_code = excluded.item_code,
                    deleted_at = null
                where public.character_equipment.revision = v_base_revision
                returning revision into v_new_revision;
            else
                if v_key = 'corp' then
                    raise exception 'Slotul corpului nu poate fi dezechipat.'
                        using errcode = '22023';
                end if;
                if v_data ? 'item_code' then
                    raise exception 'Dezechiparea nu acceptă un obiect.'
                        using errcode = '22023';
                end if;

                update public.character_equipment
                   set item_code = null,
                       deleted_at = pg_catalog.clock_timestamp()
                 where user_id = v_user_id
                   and slot = v_key
                   and deleted_at is null
                   and revision = v_base_revision
                returning revision into v_new_revision;
            end if;
        end if;

        if v_new_revision is null then
            v_conflicts := v_conflicts || pg_catalog.jsonb_build_array(
                pg_catalog.jsonb_build_object('type', v_type, 'key', v_key)
            );
        else
            v_applied := v_applied || pg_catalog.jsonb_build_array(
                pg_catalog.jsonb_build_object(
                    'type', v_type, 'key', v_key, 'revision', v_new_revision
                )
            );
        end if;
    end loop;

    v_result := pg_catalog.jsonb_build_object(
        'applied', v_applied,
        'conflicts', v_conflicts
    );

    update public.sync_batch_receipts
       set result = v_result,
           processed_at = pg_catalog.clock_timestamp()
     where user_id = v_user_id
       and operation_id = p_operation_id;

    return v_result;
end;
$$;

revoke all on function public.apply_profile_sync_batch(uuid, jsonb)
    from public, anon, authenticated;
grant execute on function public.apply_profile_sync_batch(uuid, jsonb)
    to authenticated;

do $$
begin
    if not exists (
        select 1 from pg_catalog.pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public'
          and tablename = 'characters'
    ) then
        execute 'alter publication supabase_realtime add table public.characters';
    end if;
    if not exists (
        select 1 from pg_catalog.pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public'
          and tablename = 'character_equipment'
    ) then
        execute 'alter publication supabase_realtime add table public.character_equipment';
    end if;
    if not exists (
        select 1 from pg_catalog.pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public'
          and tablename = 'cosmetic_inventory'
    ) then
        execute 'alter publication supabase_realtime add table public.cosmetic_inventory';
    end if;
end;
$$;
