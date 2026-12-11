-- Testeaza identitatea, CAS, idempotency si tombstone-uri intr-o tranzactie reversibila.
begin;

insert into auth.users (
    id, aud, role, email, raw_app_meta_data, raw_user_meta_data,
    created_at, updated_at, is_sso_user, is_anonymous
)
values
    ('a3000000-0000-4000-8000-000000000003', 'authenticated', 'authenticated',
     'sync-a@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false),
    ('a4000000-0000-4000-8000-000000000004', 'authenticated', 'authenticated',
     'sync-b@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false);

insert into public.habits (
    id, user_id, name, habit_type, difficulty, category,
    goal_value, goal_unit, frequency_type
)
values (
    'b4000000-0000-4000-8000-000000000004',
    'a4000000-0000-4000-8000-000000000004',
    'Habit al contului B', 'pozitiv', 'usor', 'sanatate', 1, 'sesiuni', 'zilnica'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', 'a3000000-0000-4000-8000-000000000003', true);

do $$
declare
    v_result jsonb;
    v_again jsonb;
    v_revision bigint;
    v_deleted_at timestamptz;
    v_visible integer;
    v_owner uuid;
begin
    v_result := public.apply_habit_sync_batch(
        'c3000000-0000-4000-8000-000000000003',
        '[{"type":"habit","key":"b3000000-0000-4000-8000-000000000003","base_revision":0,"data":{"id":"b3000000-0000-4000-8000-000000000003","user_id":"a4000000-0000-4000-8000-000000000004","name":"Citeste","habit_type":"pozitiv","difficulty":"usor","category":"invatare","goal_value":20,"goal_unit":"minute","frequency_type":"zilnica"}}]'::jsonb
    );
    v_again := public.apply_habit_sync_batch(
        'c3000000-0000-4000-8000-000000000003',
        '[{"type":"habit","key":"b3000000-0000-4000-8000-000000000003","base_revision":0,"data":{"id":"b3000000-0000-4000-8000-000000000003","name":"Citeste","habit_type":"pozitiv","difficulty":"usor","category":"invatare","goal_value":20,"goal_unit":"minute","frequency_type":"zilnica"}}]'::jsonb
    );

    if v_result is distinct from v_again
       or v_result #>> '{applied,0,revision}' is distinct from '1' then
        raise exception 'Retry-ul idempotent a modificat rezultatul lotului';
    end if;

    select user_id, revision into v_owner, v_revision
    from public.habits where id = 'b3000000-0000-4000-8000-000000000003';
    if v_owner is distinct from 'a3000000-0000-4000-8000-000000000003'
       or v_revision is distinct from 1 then
        raise exception 'RPC-ul nu a folosit identitatea din JWT';
    end if;

    v_result := public.apply_habit_sync_batch(
        'c3000000-0000-4000-8000-000000000013',
        '[{"type":"habit","key":"b3000000-0000-4000-8000-000000000003","base_revision":1,"data":{"id":"b3000000-0000-4000-8000-000000000003","name":"Citeste din nou","habit_type":"pozitiv","difficulty":"usor","category":"invatare","goal_value":20,"goal_unit":"minute","frequency_type":"zilnica"}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '2' then
        raise exception 'Revizia serverului nu a crescut la actualizare';
    end if;

    v_result := public.apply_habit_sync_batch(
        'c3000000-0000-4000-8000-000000000023',
        '[{"type":"completion","key":"b3000000-0000-4000-8000-000000000003:2026-12-11","base_revision":0,"data":{"habit_id":"b3000000-0000-4000-8000-000000000003","completed_on":"2026-12-11","outcome":"completed"}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '1' then
        raise exception 'Completarea nu a fost creata';
    end if;

    v_result := public.apply_habit_sync_batch(
        'c3000000-0000-4000-8000-000000000033',
        '[{"type":"completion","key":"b3000000-0000-4000-8000-000000000003:2026-12-11","base_revision":1,"data":{"habit_id":"b3000000-0000-4000-8000-000000000003","completed_on":"2026-12-11","outcome":"completed","deleted":true}}]'::jsonb
    );
    select deleted_at, revision into v_deleted_at, v_revision
    from public.habit_completions
    where habit_id = 'b3000000-0000-4000-8000-000000000003'
      and completed_on = date '2026-12-11';
    if v_deleted_at is null or v_revision is distinct from 2 then
        raise exception 'Anularea nu a pastrat tombstone-ul si revizia';
    end if;

    v_result := public.apply_habit_sync_batch(
        'c3000000-0000-4000-8000-000000000043',
        '[{"type":"snapshot","key":"2026-12-11","base_revision":0,"data":{"snapshot_date":"2026-12-11","is_finalized":false,"entries":[{"habit_id":"b3000000-0000-4000-8000-000000000003","habit_name":"Citeste","habit_type":"pozitiv","goal_value":20,"goal_unit":"minute","frequency_type":"zilnica","daily_result":"completat"}]}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '1' then
        raise exception 'Snapshotul cu intrare nu a fost creat';
    end if;

    v_result := public.apply_habit_sync_batch(
        'c3000000-0000-4000-8000-000000000053',
        '[{"type":"building","key":"b3000000-0000-4000-8000-000000000003","base_revision":0,"data":{"habit_id":"b3000000-0000-4000-8000-000000000003","building_type":"biblioteca","position_x":0.25,"position_y":0.75}}]'::jsonb
    );
    if v_result #>> '{applied,0,revision}' is distinct from '1' then
        raise exception 'Pozitia cladirii nu a fost sincronizata';
    end if;

    v_result := public.apply_habit_sync_batch(
        'c3000000-0000-4000-8000-000000000063',
        '[{"type":"habit","key":"b4000000-0000-4000-8000-000000000004","base_revision":0,"data":{"id":"b4000000-0000-4000-8000-000000000004","name":"Preluare interzisa","habit_type":"pozitiv","goal_value":1,"goal_unit":"sesiuni","frequency_type":"zilnica"}}]'::jsonb
    );
    if v_result #>> '{conflicts,0,type}' is distinct from 'habit' then
        raise exception 'RPC-ul a permis preluarea randului altui utilizator';
    end if;

    select count(*) into v_visible from public.habits
    where id in (
        'b3000000-0000-4000-8000-000000000003',
        'b4000000-0000-4000-8000-000000000004'
    );
    if v_visible is distinct from 1 then
        raise exception 'RLS-ul nu izoleaza rezultatul RPC-ului';
    end if;

    if pg_catalog.has_function_privilege(
        'anon', 'public.apply_habit_sync_batch(uuid,jsonb)', 'execute'
    ) then
        raise exception 'Rolul anon poate invoca RPC-ul de sincronizare';
    end if;
end;
$$;

reset role;
rollback;

select 'Sync RPC checks passed; fixture transaction rolled back' as result;
