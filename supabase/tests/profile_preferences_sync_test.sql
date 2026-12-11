-- Verifică patch-uri independente, CAS, idempotency și izolarea conturilor.
-- Identitățile și toate schimbările sunt anulate prin rollback.

begin;

insert into auth.users (
    id, aud, role, email, raw_app_meta_data, raw_user_meta_data,
    created_at, updated_at, is_sso_user, is_anonymous
)
values
    ('a7000000-0000-4000-8000-000000000007', 'authenticated', 'authenticated',
     'profile-a@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false),
    ('a8000000-0000-4000-8000-000000000008', 'authenticated', 'authenticated',
     'profile-b@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false);

set local role authenticated;
select set_config('request.jwt.claim.sub', 'a7000000-0000-4000-8000-000000000007', true);

do $$
declare
    v_result jsonb;
    v_retry jsonb;
    v_revision bigint;
    v_theme text;
    v_appearance text;
    v_accent text;
    v_sounds boolean;
    v_haptics boolean;
    v_animations boolean;
    v_reminder_enabled boolean;
    v_reminder_minute smallint;
    v_name text;
    v_count integer;
    v_opt text;
begin
    v_result := public.apply_profile_sync_batch(
        'c7000000-0000-4000-8000-000000000007',
        '[{"type":"preferences","key":"a7000000-0000-4000-8000-000000000007","base_revision":1,"data":{"theme":"forest"}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '2' then
        raise exception 'Preferința temă nu a incrementat revizia serverului';
    end if;

    v_result := public.apply_profile_sync_batch(
        'c7000000-0000-4000-8000-000000000017',
        '[{"type":"preferences","key":"a7000000-0000-4000-8000-000000000007","base_revision":1,"data":{"appearance_mode":"dark"}}]'::jsonb
    );
    if v_result #>> '{conflicts,0,type}' is distinct from 'preferences' then
        raise exception 'CAS nu a detectat revizia depășită';
    end if;

    v_result := public.apply_profile_sync_batch(
        'c7000000-0000-4000-8000-000000000027',
        '[{"type":"preferences","key":"a7000000-0000-4000-8000-000000000007","base_revision":2,"data":{"appearance_mode":"dark"}}]'::jsonb
    );
    v_retry := public.apply_profile_sync_batch(
        'c7000000-0000-4000-8000-000000000027',
        '[{"type":"preferences","key":"a7000000-0000-4000-8000-000000000007","base_revision":2,"data":{"appearance_mode":"dark"}}]'::jsonb
    );
    if v_result is distinct from v_retry
       or v_result #>> '{applied,0,revision}' is distinct from '3' then
        raise exception 'Retry-ul idempotent a modificat patch-ul';
    end if;

    select theme, appearance_mode, revision
      into v_theme, v_appearance, v_revision
      from public.profile_preferences
     where user_id = 'a7000000-0000-4000-8000-000000000007';
    if v_theme is distinct from 'forest'
       or v_appearance is distinct from 'dark'
       or v_revision is distinct from 3 then
        raise exception 'Patch-urile independente nu au fost reconciliate';
    end if;

    v_result := public.apply_profile_sync_batch(
        'c7000000-0000-4000-8000-000000000057',
        '[{"type":"preferences","key":"a7000000-0000-4000-8000-000000000007","base_revision":3,"data":{"theme":"arcane","appearance_mode":"light","accent":"petrol","sounds_enabled":false,"haptics_enabled":false,"animations_enabled":false,"daily_reminder_enabled":true,"daily_reminder_minute":420}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '4' then
        raise exception 'Maparea completa a preferintelor nu a fost aplicata';
    end if;

    select theme, appearance_mode, accent, sounds_enabled, haptics_enabled,
           animations_enabled, daily_reminder_enabled, daily_reminder_minute, revision
      into v_theme, v_appearance, v_accent, v_sounds, v_haptics,
           v_animations, v_reminder_enabled, v_reminder_minute, v_revision
      from public.profile_preferences
     where user_id = 'a7000000-0000-4000-8000-000000000007';
    if v_theme is distinct from 'arcane'
       or v_appearance is distinct from 'light'
       or v_accent is distinct from 'petrol'
       or v_sounds is distinct from false
       or v_haptics is distinct from false
       or v_animations is distinct from false
       or v_reminder_enabled is distinct from true
       or v_reminder_minute is distinct from 420
       or v_revision is distinct from 4 then
        raise exception 'Campurile preferintelor nu au fost pastrate integral';
    end if;

    foreach v_opt in array array['cloud', 'midnight', 'forest', 'parchment', 'obsidian', 'arcane'] loop
        v_result := public.apply_profile_sync_batch(
            gen_random_uuid(),
            pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                'type', 'preferences',
                'key', 'a7000000-0000-4000-8000-000000000007',
                'base_revision', v_revision,
                'data', pg_catalog.jsonb_build_object('theme', v_opt)
            ))
        );
        if v_result #>> '{applied,0,revision}' is distinct from (v_revision + 1)::text then
            raise exception 'Tema % nu a fost acceptată', v_opt;
        end if;
        v_revision := v_revision + 1;
    end loop;

    foreach v_opt in array array['system', 'light', 'dark'] loop
        v_result := public.apply_profile_sync_batch(
            gen_random_uuid(),
            pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                'type', 'preferences',
                'key', 'a7000000-0000-4000-8000-000000000007',
                'base_revision', v_revision,
                'data', pg_catalog.jsonb_build_object('appearance_mode', v_opt)
            ))
        );
        if v_result #>> '{applied,0,revision}' is distinct from (v_revision + 1)::text then
            raise exception 'Modul de aspect % nu a fost acceptat', v_opt;
        end if;
        v_revision := v_revision + 1;
    end loop;

    foreach v_opt in array array['automat', 'albastru', 'petrol', 'aramu', 'ardezie', 'violet'] loop
        v_result := public.apply_profile_sync_batch(
            gen_random_uuid(),
            pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                'type', 'preferences',
                'key', 'a7000000-0000-4000-8000-000000000007',
                'base_revision', v_revision,
                'data', pg_catalog.jsonb_build_object('accent', v_opt)
            ))
        );
        if v_result #>> '{applied,0,revision}' is distinct from (v_revision + 1)::text then
            raise exception 'Accentul % nu a fost acceptat', v_opt;
        end if;
        v_revision := v_revision + 1;
    end loop;

    v_result := public.apply_profile_sync_batch(
        'c7000000-0000-4000-8000-000000000037',
        '[{"type":"profile","key":"a7000000-0000-4000-8000-000000000007","base_revision":1,"data":{"display_name":"Alex Test"}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '2' then
        raise exception 'Numele profilului nu a fost actualizat';
    end if;
    select display_name into v_name from public.profiles
     where user_id = 'a7000000-0000-4000-8000-000000000007';
    if v_name is distinct from 'Alex Test' then
        raise exception 'Numele profilului nu a fost păstrat';
    end if;

    begin
        perform public.apply_profile_sync_batch(
            'c7000000-0000-4000-8000-000000000047',
            '[{"type":"preferences","key":"a8000000-0000-4000-8000-000000000008","base_revision":1,"data":{"theme":"arcane"}}]'::jsonb
        );
        raise exception 'RPC-ul a permis schimbarea profilului altui utilizator';
    exception when insufficient_privilege then
        null;
    end;

    select count(*) into v_count from public.profile_preferences
     where user_id in (
        'a7000000-0000-4000-8000-000000000007',
        'a8000000-0000-4000-8000-000000000008'
     );
    if v_count <> 1 then
        raise exception 'RLS nu a izolat preferințele contului A';
    end if;
end;
$$;

select set_config('request.jwt.claim.sub', 'a8000000-0000-4000-8000-000000000008', true);

do $$
declare
    v_result jsonb;
    v_theme text;
begin
    v_result := public.apply_profile_sync_batch(
        'c8000000-0000-4000-8000-000000000008',
        '[{"type":"preferences","key":"a8000000-0000-4000-8000-000000000008","base_revision":1,"data":{"theme":"arcane"}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '2' then
        raise exception 'Contul B nu și-a actualizat propriile preferințe';
    end if;

    select theme into v_theme from public.profile_preferences
     where user_id = 'a8000000-0000-4000-8000-000000000008';
    if v_theme is distinct from 'arcane' then
        raise exception 'Preferința contului B nu a fost salvată';
    end if;
end;
$$;

reset role;
rollback;

select 'Profile preference sync checks passed; fixture transaction rolled back' as result;
