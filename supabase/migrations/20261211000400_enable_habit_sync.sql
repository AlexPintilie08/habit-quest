-- API atomica si idempotenta pentru modelele Habit Engine deja folosite in aplicatie.
-- Identitatea proprietarului este intotdeauna citita din JWT, niciodata din payload.

alter table public.progression_events
    add column client_event_id text;

alter table public.progression_events
    add constraint progression_events_user_client_event_key
    unique (user_id, client_event_id);

create table public.sync_batch_receipts (
    user_id uuid not null references auth.users(id) on delete cascade,
    operation_id uuid not null,
    result jsonb not null default '{}'::jsonb
        check (pg_catalog.jsonb_typeof(result) = 'object'),
    processed_at timestamptz not null default pg_catalog.clock_timestamp(),
    primary key (user_id, operation_id)
);

alter table public.sync_batch_receipts enable row level security;
revoke all on public.sync_batch_receipts from public, anon, authenticated;
grant all on public.sync_batch_receipts to service_role;

create function public.apply_habit_sync_batch(p_operation_id uuid, p_operations jsonb)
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
    v_id uuid;
    v_habit_id uuid;
    v_snapshot_id uuid;
    v_name text;
    v_habit_type text;
    v_difficulty text;
    v_category text;
    v_goal_value integer;
    v_goal_unit text;
    v_frequency_type text;
    v_building_type text;
    v_weekly_target smallint;
    v_position_x numeric;
    v_position_y numeric;
    v_created_at timestamptz;
    v_archived boolean;
    v_deleted boolean;
    v_completed_on date;
    v_outcome text;
    v_completed_at timestamptz;
    v_snapshot_date date;
    v_is_finalized boolean;
    v_entry jsonb;
    v_daily_result text;
    v_weekly_result text;
    v_rows integer;
    v_entries jsonb;
begin
    if v_user_id is null then
        raise exception 'Autentificarea este necesara pentru sincronizare.'
            using errcode = '42501';
    end if;

    if p_operation_id is null
       or p_operations is null
       or pg_catalog.jsonb_typeof(p_operations) <> 'array'
       or pg_catalog.jsonb_array_length(p_operations) > 500 then
        raise exception 'Lotul de sincronizare nu este valid.'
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
            raise exception 'Operatia de sincronizare nu este valida.'
                using errcode = '22023';
        end if;

        v_data := v_operation -> 'data';
        v_type := v_operation ->> 'type';
        v_key := nullif(pg_catalog.btrim(v_operation ->> 'key'), '');
        v_base_revision := coalesce((v_operation ->> 'base_revision')::bigint, 0);
        v_new_revision := null;

        if v_key is null or v_base_revision < 0 then
            raise exception 'Identificatorul sau revizia operatiei nu este valida.'
                using errcode = '22023';
        end if;

        if v_type = 'habit' then
            select item.id, item.name, item.habit_type, item.difficulty, item.category,
                   item.goal_value, item.goal_unit, item.frequency_type, item.weekly_target,
                   item.created_at, item.archived, item.deleted
            into v_id, v_name, v_habit_type, v_difficulty, v_category,
                 v_goal_value, v_goal_unit, v_frequency_type, v_weekly_target,
                 v_created_at, v_archived, v_deleted
            from pg_catalog.jsonb_to_record(v_data) as item(
                id uuid, name text, habit_type text, difficulty text, category text,
                goal_value integer, goal_unit text, frequency_type text,
                weekly_target smallint, created_at timestamptz,
                archived boolean, deleted boolean
            );

            insert into public.habits (
                id, user_id, name, habit_type, difficulty, category,
                goal_value, goal_unit, frequency_type, weekly_target,
                created_at, archived_at, deleted_at
            ) values (
                v_id, v_user_id, v_name, v_habit_type, v_difficulty, v_category,
                v_goal_value, v_goal_unit, v_frequency_type, v_weekly_target,
                coalesce(v_created_at, pg_catalog.clock_timestamp()),
                case when coalesce(v_archived, false) then pg_catalog.clock_timestamp() else null end,
                case when coalesce(v_deleted, false) then pg_catalog.clock_timestamp() else null end
            )
            on conflict (id) do update set
                name = excluded.name,
                habit_type = excluded.habit_type,
                difficulty = excluded.difficulty,
                category = excluded.category,
                goal_value = excluded.goal_value,
                goal_unit = excluded.goal_unit,
                frequency_type = excluded.frequency_type,
                weekly_target = excluded.weekly_target,
                archived_at = case when coalesce(v_archived, false)
                    then coalesce(public.habits.archived_at, pg_catalog.clock_timestamp()) else null end,
                deleted_at = case when coalesce(v_deleted, false)
                    then coalesce(public.habits.deleted_at, pg_catalog.clock_timestamp()) else null end
            where public.habits.user_id = v_user_id
              and public.habits.revision = v_base_revision
            returning revision into v_new_revision;

        elsif v_type = 'completion' then
            select item.habit_id, item.completed_on, item.outcome,
                   item.completed_at, item.deleted
            into v_habit_id, v_completed_on, v_outcome, v_completed_at, v_deleted
            from pg_catalog.jsonb_to_record(v_data) as item(
                habit_id uuid, completed_on date, outcome text,
                completed_at timestamptz, deleted boolean
            );

            insert into public.habit_completions (
                user_id, habit_id, completed_on, outcome, completed_at, deleted_at
            ) values (
                v_user_id, v_habit_id, v_completed_on, v_outcome,
                coalesce(v_completed_at, pg_catalog.clock_timestamp()),
                case when coalesce(v_deleted, false) then pg_catalog.clock_timestamp() else null end
            )
            on conflict (user_id, habit_id, completed_on) do update set
                outcome = excluded.outcome,
                deleted_at = case when coalesce(v_deleted, false)
                    then coalesce(public.habit_completions.deleted_at, pg_catalog.clock_timestamp()) else null end
            where public.habit_completions.revision = v_base_revision
            returning revision into v_new_revision;

        elsif v_type = 'snapshot' then
            select item.snapshot_date, item.is_finalized,
                   coalesce(item.entries, '[]'::jsonb)
            into v_snapshot_date, v_is_finalized, v_entries
            from pg_catalog.jsonb_to_record(v_data) as item(
                snapshot_date date, is_finalized boolean, entries jsonb
            );

            if v_snapshot_date is null
               or pg_catalog.jsonb_typeof(v_entries) <> 'array'
               or pg_catalog.jsonb_array_length(v_entries) > 100 then
                raise exception 'Snapshotul de sincronizare nu este valid.'
                    using errcode = '22023';
            end if;

            insert into public.daily_snapshots (user_id, snapshot_date, is_finalized)
            values (v_user_id, v_snapshot_date, coalesce(v_is_finalized, false))
            on conflict (user_id, snapshot_date) do update set
                is_finalized = excluded.is_finalized
            where public.daily_snapshots.revision = v_base_revision
            returning id, revision into v_snapshot_id, v_new_revision;

            if v_new_revision is not null then
                for v_entry in
                    select item.value from pg_catalog.jsonb_array_elements(v_entries) as item(value)
                loop
                    if pg_catalog.jsonb_typeof(v_entry) <> 'object' then
                        raise exception 'Intrarea snapshotului nu este valida.'
                            using errcode = '22023';
                    end if;

                    select item.habit_id, item.habit_name, item.habit_type,
                           item.goal_value, item.goal_unit, item.frequency_type,
                           item.weekly_target, item.daily_result, item.weekly_result
                    into v_habit_id, v_name, v_habit_type, v_goal_value,
                         v_goal_unit, v_frequency_type, v_weekly_target,
                         v_daily_result, v_weekly_result
                    from pg_catalog.jsonb_to_record(v_entry) as item(
                        habit_id uuid, habit_name text, habit_type text,
                        goal_value integer, goal_unit text, frequency_type text,
                        weekly_target smallint, daily_result text, weekly_result text
                    );

                    insert into public.daily_snapshot_entries (
                        user_id, snapshot_id, habit_id, habit_name, habit_type,
                        goal_value, goal_unit, frequency_type, weekly_target,
                        daily_result, weekly_result
                    ) values (
                        v_user_id, v_snapshot_id, v_habit_id, v_name, v_habit_type,
                        v_goal_value, v_goal_unit, v_frequency_type, v_weekly_target,
                        v_daily_result, v_weekly_result
                    )
                    on conflict (snapshot_id, habit_id) do update set
                        habit_name = excluded.habit_name,
                        habit_type = excluded.habit_type,
                        goal_value = excluded.goal_value,
                        goal_unit = excluded.goal_unit,
                        frequency_type = excluded.frequency_type,
                        weekly_target = excluded.weekly_target,
                        daily_result = excluded.daily_result,
                        weekly_result = excluded.weekly_result
                    where public.daily_snapshot_entries.user_id = v_user_id;

                    get diagnostics v_rows = row_count;
                    if v_rows = 0 then
                        raise exception 'Intrarea snapshotului nu a putut fi salvata.'
                            using errcode = '40001';
                    end if;
                end loop;
            end if;

        elsif v_type = 'building' then
            select item.habit_id, item.building_type, item.position_x, item.position_y
            into v_habit_id, v_building_type, v_position_x, v_position_y
            from pg_catalog.jsonb_to_record(v_data) as item(
                habit_id uuid, building_type text, position_x numeric, position_y numeric
            );

            insert into public.village_buildings (
                user_id, habit_id, building_type, position_x, position_y
            ) values (
                v_user_id, v_habit_id, v_building_type, v_position_x, v_position_y
            )
            on conflict (user_id, habit_id) do update set
                building_type = excluded.building_type,
                position_x = excluded.position_x,
                position_y = excluded.position_y
            where public.village_buildings.revision = v_base_revision
            returning revision into v_new_revision;

        else
            raise exception 'Tip de operatie de sincronizare neacceptat.'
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

revoke all on function public.apply_habit_sync_batch(uuid, jsonb)
    from public, anon, authenticated;
grant execute on function public.apply_habit_sync_batch(uuid, jsonb)
    to authenticated;

do $$
declare
    v_table text;
begin
    foreach v_table in array array[
        'habits', 'habit_completions', 'daily_snapshots',
        'daily_snapshot_entries', 'progression_events', 'village_buildings'
    ] loop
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
