begin;
select plan(6);

select has_column('public', 'habits', 'revision', 'Obiceiurile au revizie generată de server');
select has_column('public', 'habit_completions', 'deleted_at', 'Completările păstrează tombstone la anulare');
select has_column('public', 'daily_snapshot_entries', 'revision', 'Intrările istorice au revizie');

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

select is(
    (select revision from public.habits where id = 'b3000000-0000-4000-8000-000000000003'),
    2::bigint,
    'Revizia obiceiului este administrată de server și crește la editare'
);

insert into public.daily_snapshots (user_id, snapshot_date)
values ('a3000000-0000-4000-8000-000000000003', current_date);

select throws_ok(
    $$
        insert into public.daily_snapshot_entries (
            user_id, snapshot_id, habit_id, daily_result
        )
        select
            'a3000000-0000-4000-8000-000000000003',
            id,
            'b4000000-0000-4000-8000-000000000004',
            'inAsteptare'
        from public.daily_snapshots
        where user_id = 'a3000000-0000-4000-8000-000000000003'
          and snapshot_date = current_date
    $$,
    '23503',
    'O intrare de istoric nu poate indica obiceiul altui cont'
);

insert into public.habit_completions (
    user_id, habit_id, completed_on, outcome
) values (
    'a3000000-0000-4000-8000-000000000003',
    'b3000000-0000-4000-8000-000000000003',
    current_date,
    'completed'
);

update public.habit_completions
set deleted_at = clock_timestamp(), revision = 900
where user_id = 'a3000000-0000-4000-8000-000000000003'
  and habit_id = 'b3000000-0000-4000-8000-000000000003'
  and completed_on = current_date;

select is(
    (select revision from public.habit_completions
     where user_id = 'a3000000-0000-4000-8000-000000000003'
       and habit_id = 'b3000000-0000-4000-8000-000000000003'
       and completed_on = current_date),
    2::bigint,
    'Anularea păstrează tombstone-ul și primește o revizie nouă'
);

select * from finish();
rollback;
