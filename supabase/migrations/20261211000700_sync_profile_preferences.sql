-- Sincronizează patch-uri de profil folosind reviziile și receipts existente.
-- Proprietarul este întotdeauna citit din JWT; cheia primită este verificată.

create function public.apply_profile_sync_batch(p_operation_id uuid, p_operations jsonb)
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

        if v_key is distinct from v_user_id::text or v_base_revision < 0 then
            raise exception 'Identitatea sau revizia profilului nu este validă.'
                using errcode = '42501';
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

        else
            raise exception 'Tip de operație de profil neacceptat.'
                using errcode = '22023';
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
declare
    v_table text;
begin
    foreach v_table in array array['profiles', 'profile_preferences'] loop
        if not exists (
            select 1 from pg_catalog.pg_publication_tables
            where pubname = 'supabase_realtime'
              and schemaname = 'public'
              and tablename = v_table
        ) then
            execute pg_catalog.format(
                'alter publication supabase_realtime add table public.%I', v_table
            );
        end if;
    end loop;
end;
$$;
