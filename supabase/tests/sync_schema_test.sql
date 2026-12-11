begin;

do $$
declare
    v_revision bigint;
    v_has_column boolean;
begin
    select exists (
        select 1 from information_schema.columns
        where table_schema = 'public' and table_name = 'habits' and column_name = 'revision'
    ) into v_has_column;
    if not v_has_column then raise exception 'Obiceiurile nu au revizie generată de server'; end if;

    select exists (
        select 1 from information_schema.columns
        where table_schema = 'public' and table_name = 'habit_completions' and column_name = 'deleted_at'
    ) into v_has_column;
    if not v_has_column then raise exception 'Completările nu păstrează tombstone la anulare'; end if;

    select exists (
        select 1 from information_schema.columns
        where table_schema = 'public' and table_name = 'daily_snapshot_entries' and column_name = 'revision'
    ) into v_has_column;
    if not v_has_column then raise exception 'Intrările istorice nu au revizie'; end if;
end;
$$;

insert into auth.users (
    id, aud, role, email, raw_app_meta_data, raw_user_meta_data,
    created_at, updated_at, is_sso_user, is_anonymous
) values
    ('a3000000-0000-4000-8000-000000000003', 'authenticated', 'authenticated',
     'sync-schema-a@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false),
    ('a4000000-0000-4000-8000-000000000004', 'authenticated', 'authenticated',
     'sync-schema-b@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false);

insert into public.habits (
    id, user_id, name, habit_type, goal_value, goal_unit, frequency_type
) values
    ('b3000000-0000-4000-8000-000000000003',
     'a3000000-0000-4000-8000-000000000003', 'Sync fixture', 'pozitiv', 1, 'sesiuni', 'zilnica'),
    ('b4000000-0000-4000-8000-000000000004',
     'a4000000-0000-4000-8000-000000000004', 'Other owner fixture', 'pozitiv', 1, 'sesiuni', 'zilnica');

update public.habits
set name = 'Sync fixture updated', revision = 900
where id = 'b3000000-0000-4000-8000-000000000003';

do $$
declare
    v_revision bigint;
    v_snapshot_id uuid;
begin
    select revision into v_revision from public.habits
    where id = 'b3000000-0000-4000-8000-000000000003';
    if v_revision is distinct from 2 then
        raise exception 'Revizia obiceiului trebuie să fie 2, nu %', v_revision;
    end if;

    insert into public.daily_snapshots (user_id, snapshot_date)
    values ('a3000000-0000-4000-8000-000000000003', current_date)
    returning id into v_snapshot_id;

    begin
        insert into public.daily_snapshot_entries (user_id, snapshot_id, habit_id, daily_result)
        values (
            'a3000000-0000-4000-8000-000000000003', v_snapshot_id,
            'b4000000-0000-4000-8000-000000000004', 'inAsteptare'
        );
        raise exception 'Istoricul a acceptat obiceiul altui cont';
    exception when foreign_key_violation then
        null;
    end;
end;
$$;

insert into public.habit_completions (user_id, habit_id, completed_on, outcome)
values (
    'a3000000-0000-4000-8000-000000000003',
    'b3000000-0000-4000-8000-000000000003', current_date, 'completed'
);

update public.habit_completions
set deleted_at = clock_timestamp(), revision = 900
where user_id = 'a3000000-0000-4000-8000-000000000003'
  and habit_id = 'b3000000-0000-4000-8000-000000000003'
  and completed_on = current_date;

do $$
declare
    v_revision bigint;
begin
    select revision into v_revision from public.habit_completions
    where user_id = 'a3000000-0000-4000-8000-000000000003'
      and habit_id = 'b3000000-0000-4000-8000-000000000003'
      and completed_on = current_date;
    if v_revision is distinct from 2 then
        raise exception 'Tombstone-ul trebuie să primească revizia 2, nu %', v_revision;
    end if;
end;
$$;

rollback;
select 'Sync schema checks passed; fixture transaction rolled back' as result;
