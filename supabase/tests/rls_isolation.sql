-- Test read/write RLS for two temporary auth identities.
-- Every fixture is inside this transaction and is rolled back at the end.

begin;

insert into auth.users (
    id, aud, role, email, raw_app_meta_data, raw_user_meta_data,
    created_at, updated_at, is_sso_user, is_anonymous
)
values
    ('a1000000-0000-4000-8000-000000000001', 'authenticated', 'authenticated',
     'rls-a@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false),
    ('a2000000-0000-4000-8000-000000000002', 'authenticated', 'authenticated',
     'rls-b@example.invalid', '{}'::jsonb, '{}'::jsonb, now(), now(), false, false);

insert into public.habits (
    id, user_id, name, habit_type, difficulty, category,
    goal_value, goal_unit, frequency_type, weekly_target
)
values
    ('b1000000-0000-4000-8000-000000000001',
     'a1000000-0000-4000-8000-000000000001', 'RLS test habit A', 'pozitiv', 'usor',
     'sanatate', 1, 'sesiuni', 'zilnica', null),
    ('b2000000-0000-4000-8000-000000000002',
     'a2000000-0000-4000-8000-000000000002', 'RLS test habit B', 'pozitiv', 'usor',
     'sanatate', 1, 'sesiuni', 'zilnica', null);

do $$
declare
    protected_tables integer;
begin
    select count(*) into protected_tables
    from pg_catalog.pg_class as relation
    join pg_catalog.pg_namespace as schema on schema.oid = relation.relnamespace
    where schema.nspname = 'public'
      and relation.relname in (
          'profiles', 'profile_preferences', 'habits', 'habit_completions',
          'daily_snapshots', 'daily_snapshot_entries', 'progression_events',
          'achieved_milestones', 'village_buildings', 'cosmetic_inventory',
          'characters', 'character_equipment', 'reward_grants'
      )
      and relation.relrowsecurity;

    if protected_tables <> 13 then
        raise exception 'Expected RLS on 13 personal tables; found %', protected_tables;
    end if;

    if not exists (select 1 from public.profiles where user_id = 'a1000000-0000-4000-8000-000000000001')
       or not exists (
           select 1 from public.profile_preferences
           where user_id = 'a2000000-0000-4000-8000-000000000002'
       )
       or not exists (
           select 1 from public.cosmetic_inventory
           where user_id = 'a1000000-0000-4000-8000-000000000001'
             and item_code = 'corp_aventurier'
       ) then
        raise exception 'Auth user trigger did not initialize profile, preferences, and starter item';
    end if;

    insert into public.characters (user_id)
    values ('a1000000-0000-4000-8000-000000000001');

    insert into public.character_equipment (user_id, slot, item_code)
    values ('a1000000-0000-4000-8000-000000000001', 'corp', 'corp_aventurier');
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub', 'a1000000-0000-4000-8000-000000000001', true);

do $$
declare
    visible_count integer;
    changed_count integer;
begin
    select count(*) into visible_count
    from public.habits
    where id in (
        'b1000000-0000-4000-8000-000000000001',
        'b2000000-0000-4000-8000-000000000002'
    );
    if visible_count <> 1 then
        raise exception 'RLS isolation failed for test user A: saw % habits', visible_count;
    end if;

    update public.habits
    set name = 'RLS cross-user update must not persist'
    where id = 'b2000000-0000-4000-8000-000000000002';
    get diagnostics changed_count = row_count;
    if changed_count <> 0 then
        raise exception 'RLS allowed test user A to update user B data';
    end if;

    begin
        insert into public.habits (
            user_id, name, habit_type, goal_value, goal_unit, frequency_type
        ) values (
            'a2000000-0000-4000-8000-000000000002', 'RLS cross-user insert',
            'pozitiv', 1, 'sesiuni', 'zilnica'
        );
        raise exception 'RLS allowed test user A to insert for user B';
    exception when insufficient_privilege then
        null;
    end;

    begin
        insert into public.habit_completions (
            user_id, habit_id, completed_on, outcome
        ) values (
            'a1000000-0000-4000-8000-000000000001',
            'b2000000-0000-4000-8000-000000000002', current_date, 'completed'
        );
        raise exception 'Ownership foreign key allowed a cross-user completion';
    exception when foreign_key_violation then
        null;
    end;

    begin
        insert into public.cosmetic_inventory (user_id, item_code, grant_source)
        values ('a1000000-0000-4000-8000-000000000001', 'sabie_fier', 'reward');
        raise exception 'Client role can write cosmetic inventory';
    exception when insufficient_privilege then
        null;
    end;

    if not exists (
        select 1 from public.character_equipment
        where user_id = 'a1000000-0000-4000-8000-000000000001'
          and slot = 'corp' and item_code = 'corp_aventurier'
    ) then
        raise exception 'RLS a ascuns echipamentul propriu.';
    end if;

    begin
        insert into public.character_equipment (user_id, slot, item_code)
        values (
            'a1000000-0000-4000-8000-000000000001',
            'armaPrincipala',
            'sabie_fier'
        );
        raise exception 'Clientul nu trebuie să scrie direct în echipament.';
    exception when insufficient_privilege then
        null;
    end;
end;
$$;

select set_config('request.jwt.claim.sub', 'a2000000-0000-4000-8000-000000000002', true);

do $$
declare
    visible_count integer;
begin
    select count(*) into visible_count
    from public.habits
    where id in (
        'b1000000-0000-4000-8000-000000000001',
        'b2000000-0000-4000-8000-000000000002'
    );
    if visible_count <> 1 then
        raise exception 'RLS isolation failed for test user B: saw % habits', visible_count;
    end if;
end;
$$;

reset role;
set local role anon;

do $$
begin
    begin
        perform count(*) from public.habits;
        raise exception 'Anonymous role can read personal habits';
    exception when insufficient_privilege then
        null;
    end;

    if not exists (select 1 from public.cosmetic_catalog where item_code = 'corp_aventurier') then
        raise exception 'Anonymous role cannot read the public cosmetic catalog';
    end if;
end;
$$;

reset role;
rollback;

select 'RLS isolation passed; fixture transaction rolled back' as result;
