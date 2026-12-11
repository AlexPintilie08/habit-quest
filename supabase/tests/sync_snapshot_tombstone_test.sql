begin;

insert into auth.users (
    id, aud, role, email, raw_app_meta_data, raw_user_meta_data,
    created_at, updated_at, is_sso_user, is_anonymous
)
values (
    'a5000000-0000-4000-8000-000000000005', 'authenticated', 'authenticated',
    'snapshot-sync@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false
);

set local role authenticated;
select set_config('request.jwt.claim.sub', 'a5000000-0000-4000-8000-000000000005', true);

do $$
declare
    v_result jsonb;
    v_deleted_at timestamptz;
    v_revision bigint;
begin
    v_result := public.apply_habit_sync_batch(
        'c5000000-0000-4000-8000-000000000005',
        '[{"type":"habit","key":"b5000000-0000-4000-8000-000000000005","base_revision":0,"data":{"id":"b5000000-0000-4000-8000-000000000005","name":"Citeste","habit_type":"pozitiv","goal_value":1,"goal_unit":"sesiuni","frequency_type":"zilnica"}}]'::jsonb
    );

    v_result := public.apply_habit_sync_batch(
        'c5000000-0000-4000-8000-000000000015',
        '[{"type":"snapshot","key":"2026-12-11","base_revision":0,"data":{"snapshot_date":"2026-12-11","is_finalized":true,"entries":[{"habit_id":"b5000000-0000-4000-8000-000000000005","habit_name":"Citeste","habit_type":"pozitiv","goal_value":1,"goal_unit":"sesiuni","frequency_type":"zilnica","daily_result":"completat"}]}}]'::jsonb
    );

    v_result := public.apply_habit_sync_batch(
        'c5000000-0000-4000-8000-000000000025',
        '[{"type":"snapshot","key":"2026-12-11","base_revision":1,"data":{"snapshot_date":"2026-12-11","is_finalized":true,"deleted":true}}]'::jsonb
    );

    select deleted_at, revision into v_deleted_at, v_revision
    from public.daily_snapshots where snapshot_date = date '2026-12-11';
    if v_deleted_at is null or v_revision is distinct from 2 then
        raise exception 'Resetarea nu a produs tombstone-ul versionat al snapshotului';
    end if;

    if not exists (
        select 1 from public.daily_snapshot_entries
        where habit_id = 'b5000000-0000-4000-8000-000000000005'
    ) then
        raise exception 'Intrarea istorica nu a fost pastrata ca referinta';
    end if;
end;
$$;

reset role;
rollback;
select 'Snapshot tombstone passed; fixture transaction rolled back' as result;
