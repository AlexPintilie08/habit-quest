-- Schema initială pentru datele sincronizabile Habit Quest.
-- Nu modifică tabele existente și păstrează ștergerile de obicei prin tombstone.

create table public.profiles (
    user_id uuid primary key references auth.users(id) on delete cascade,
    display_name text check (display_name is null or char_length(display_name) <= 80),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table public.profile_preferences (
    user_id uuid primary key references auth.users(id) on delete cascade,
    theme text not null default 'cloud'
        check (theme in ('cloud', 'midnight', 'forest', 'parchment', 'obsidian', 'arcane')),
    appearance_mode text not null default 'system'
        check (appearance_mode in ('system', 'light', 'dark')),
    accent text not null default 'automat'
        check (accent in ('automat', 'albastru', 'petrol', 'aramu', 'ardezie', 'violet')),
    sounds_enabled boolean not null default true,
    haptics_enabled boolean not null default true,
    animations_enabled boolean not null default true,
    daily_reminder_enabled boolean not null default false,
    daily_reminder_minute smallint not null default 1200
        check (daily_reminder_minute between 0 and 1439),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table public.habits (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    name text not null check (char_length(btrim(name)) between 1 and 60),
    habit_type text not null check (habit_type in ('pozitiv', 'negativ')),
    difficulty text check (difficulty is null or difficulty in ('usor', 'mediu', 'dificil')),
    category text check (
        category is null or category in (
            'activitateFizica', 'invatare', 'disciplina', 'sanatate', 'creativitate'
        )
    ),
    goal_value integer not null check (goal_value > 0),
    goal_unit text not null check (goal_unit in ('minute', 'sesiuni')),
    frequency_type text not null check (frequency_type in ('zilnica', 'saptamanala')),
    weekly_target smallint,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    archived_at timestamptz,
    deleted_at timestamptz,
    unique (user_id, id),
    check (
        (frequency_type = 'zilnica' and weekly_target is null)
        or (frequency_type = 'saptamanala' and weekly_target between 1 and 7)
    ),
    check (
        (goal_unit = 'minute' and goal_value between 1 and 1440)
        or (goal_unit = 'sesiuni' and goal_value between 1 and 100)
    )
);

create index habits_user_active_idx
    on public.habits (user_id, created_at desc)
    where archived_at is null and deleted_at is null;

create table public.habit_completions (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    habit_id uuid not null,
    completed_on date not null,
    outcome text not null check (outcome in ('completed', 'avoided')),
    completed_at timestamptz not null default now(),
    unique (user_id, habit_id, completed_on),
    foreign key (user_id, habit_id)
        references public.habits(user_id, id) on delete restrict
);

create index habit_completions_user_date_idx
    on public.habit_completions (user_id, completed_on desc);

create table public.daily_snapshots (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    snapshot_date date not null,
    is_finalized boolean not null default false,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (user_id, snapshot_date),
    unique (user_id, id)
);

create table public.daily_snapshot_entries (
    user_id uuid not null references auth.users(id) on delete cascade,
    snapshot_id uuid not null,
    habit_id uuid not null,
    habit_name text,
    habit_type text check (habit_type is null or habit_type in ('pozitiv', 'negativ')),
    goal_value integer check (goal_value is null or goal_value > 0),
    goal_unit text check (goal_unit is null or goal_unit in ('minute', 'sesiuni')),
    frequency_type text check (
        frequency_type is null or frequency_type in ('zilnica', 'saptamanala')
    ),
    weekly_target smallint check (weekly_target is null or weekly_target between 1 and 7),
    daily_result text not null check (
        daily_result in ('inAsteptare', 'completat', 'ratat', 'evitat', 'abatere', 'necunoscut', 'pauza')
    ),
    weekly_result text check (
        weekly_result is null or weekly_result in (
            'inAsteptare', 'completat', 'ratat', 'evitat', 'abatere', 'necunoscut', 'pauza'
        )
    ),
    created_at timestamptz not null default now(),
    primary key (snapshot_id, habit_id),
    foreign key (user_id, snapshot_id)
        references public.daily_snapshots(user_id, id) on delete cascade
);

create index daily_snapshot_entries_user_habit_idx
    on public.daily_snapshot_entries (user_id, habit_id, snapshot_id);

create table public.progression_events (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    habit_id uuid,
    event_type text not null check (char_length(btrim(event_type)) > 0),
    occurred_at timestamptz not null default now(),
    payload jsonb not null default '{}'::jsonb check (jsonb_typeof(payload) = 'object'),
    unique (user_id, id)
);

create index progression_events_user_time_idx
    on public.progression_events (user_id, occurred_at desc);

create table public.achieved_milestones (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    milestone_code text not null check (char_length(btrim(milestone_code)) > 0),
    achieved_at timestamptz not null default now(),
    evidence jsonb not null default '{}'::jsonb check (jsonb_typeof(evidence) = 'object'),
    unique (user_id, milestone_code)
);

create table public.village_buildings (
    user_id uuid not null references auth.users(id) on delete cascade,
    habit_id uuid not null,
    building_type text not null check (
        building_type in ('biblioteca', 'arena', 'fantana', 'sanctuar', 'atelier', 'locuinta')
    ),
    position_x numeric(6, 5) not null check (position_x between 0 and 1),
    position_y numeric(6, 5) not null check (position_y between 0 and 1),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    primary key (user_id, habit_id),
    foreign key (user_id, habit_id)
        references public.habits(user_id, id) on delete cascade
);

create table public.cosmetic_catalog (
    item_code text primary key,
    name text not null,
    item_type text not null check (
        item_type in ('corp', 'par', 'casca', 'armura', 'manusi', 'pantaloni',
                      'incaltaminte', 'mantie', 'arma', 'scut', 'accesoriu')
    ),
    slot text not null check (
        slot in ('corp', 'par', 'casca', 'armura', 'manusi', 'pantaloni',
                 'incaltaminte', 'mantie', 'armaPrincipala', 'armaSecundara', 'accesoriu')
    ),
    description text,
    metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata) = 'object'),
    is_available boolean not null default true,
    created_at timestamptz not null default now()
);

insert into public.cosmetic_catalog (item_code, name, item_type, slot, description)
values
    ('corp_aventurier', 'Aventurier', 'corp', 'corp', 'Ilustrația de bază existentă.'),
    ('sabie_fier', 'Sabie de fier', 'arma', 'armaPrincipala', 'Definiție existentă fără sprite dedicat.'),
    ('sabie_bronz', 'Sabie de bronz', 'arma', 'armaPrincipala', 'Definiție existentă fără sprite dedicat.'),
    ('armura_piele', 'Armură de piele', 'armura', 'armura', 'Definiție existentă fără sprite dedicat.');

create table public.cosmetic_inventory (
    user_id uuid not null references auth.users(id) on delete cascade,
    item_code text not null references public.cosmetic_catalog(item_code) on delete restrict,
    granted_at timestamptz not null default now(),
    grant_source text not null check (grant_source in ('starter', 'reward', 'admin')),
    primary key (user_id, item_code)
);

create table public.characters (
    user_id uuid primary key references auth.users(id) on delete cascade,
    display_name text check (display_name is null or char_length(display_name) <= 40),
    character_class text check (
        character_class is null or character_class in ('razboinic', 'mag', 'arcas', 'paladin')
    ),
    gender text,
    appearance jsonb not null default '{}'::jsonb check (jsonb_typeof(appearance) = 'object'),
    palette jsonb not null default '{}'::jsonb check (jsonb_typeof(palette) = 'object'),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table public.character_equipment (
    user_id uuid not null references public.characters(user_id) on delete cascade,
    slot text not null check (
        slot in ('corp', 'par', 'casca', 'armura', 'manusi', 'pantaloni',
                 'incaltaminte', 'mantie', 'armaPrincipala', 'armaSecundara', 'accesoriu')
    ),
    item_code text not null references public.cosmetic_catalog(item_code) on delete restrict,
    updated_at timestamptz not null default now(),
    primary key (user_id, slot)
);

create table public.reward_catalog (
    reward_code text primary key,
    name text not null,
    description text,
    metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata) = 'object'),
    is_available boolean not null default true,
    created_at timestamptz not null default now()
);

create table public.reward_grants (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references auth.users(id) on delete cascade,
    reward_code text not null references public.reward_catalog(reward_code) on delete restrict,
    source_event_id uuid,
    granted_at timestamptz not null default now(),
    unique (user_id, reward_code),
    foreign key (user_id, source_event_id)
        references public.progression_events(user_id, id) on delete set null (source_event_id)
);

create index reward_grants_user_time_idx
    on public.reward_grants (user_id, granted_at desc);

create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    new.updated_at := pg_catalog.now();
    return new;
end;
$$;

revoke all on function public.set_updated_at() from public, anon, authenticated;

create trigger profiles_set_updated_at
    before update on public.profiles
    for each row execute function public.set_updated_at();
create trigger profile_preferences_set_updated_at
    before update on public.profile_preferences
    for each row execute function public.set_updated_at();
create trigger habits_set_updated_at
    before update on public.habits
    for each row execute function public.set_updated_at();
create trigger daily_snapshots_set_updated_at
    before update on public.daily_snapshots
    for each row execute function public.set_updated_at();
create trigger village_buildings_set_updated_at
    before update on public.village_buildings
    for each row execute function public.set_updated_at();
create trigger characters_set_updated_at
    before update on public.characters
    for each row execute function public.set_updated_at();
create trigger character_equipment_set_updated_at
    before update on public.character_equipment
    for each row execute function public.set_updated_at();

create function public.create_profile_for_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
    profile_name text;
begin
    profile_name := nullif(pg_catalog.btrim(new.raw_user_meta_data ->> 'display_name'), '');

    insert into public.profiles (user_id, display_name)
    values (new.id, profile_name)
    on conflict (user_id) do nothing;

    insert into public.profile_preferences (user_id)
    values (new.id)
    on conflict (user_id) do nothing;

    return new;
end;
$$;

revoke all on function public.create_profile_for_auth_user() from public, anon, authenticated;

create trigger on_auth_user_created
    after insert on auth.users
    for each row execute function public.create_profile_for_auth_user();

alter table public.profiles enable row level security;
alter table public.profile_preferences enable row level security;
alter table public.habits enable row level security;
alter table public.habit_completions enable row level security;
alter table public.daily_snapshots enable row level security;
alter table public.daily_snapshot_entries enable row level security;
alter table public.progression_events enable row level security;
alter table public.achieved_milestones enable row level security;
alter table public.village_buildings enable row level security;
alter table public.cosmetic_catalog enable row level security;
alter table public.cosmetic_inventory enable row level security;
alter table public.characters enable row level security;
alter table public.character_equipment enable row level security;
alter table public.reward_catalog enable row level security;
alter table public.reward_grants enable row level security;

create policy profiles_select_own on public.profiles
    for select to authenticated using ((select auth.uid()) = user_id);
create policy profiles_insert_own on public.profiles
    for insert to authenticated with check ((select auth.uid()) = user_id);
create policy profiles_update_own on public.profiles
    for update to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

create policy profile_preferences_manage_own on public.profile_preferences
    for all to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

create policy habits_select_own on public.habits
    for select to authenticated using ((select auth.uid()) = user_id);
create policy habits_insert_own on public.habits
    for insert to authenticated with check ((select auth.uid()) = user_id);
create policy habits_update_own on public.habits
    for update to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

create policy habit_completions_manage_own on public.habit_completions
    for all to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);
create policy daily_snapshots_manage_own on public.daily_snapshots
    for all to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);
create policy daily_snapshot_entries_manage_own on public.daily_snapshot_entries
    for all to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

create policy progression_events_select_own on public.progression_events
    for select to authenticated using ((select auth.uid()) = user_id);
create policy achieved_milestones_select_own on public.achieved_milestones
    for select to authenticated using ((select auth.uid()) = user_id);

create policy village_buildings_manage_own on public.village_buildings
    for all to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);
create policy characters_manage_own on public.characters
    for all to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);
create policy character_equipment_manage_own on public.character_equipment
    for all to authenticated using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

create policy cosmetic_catalog_read on public.cosmetic_catalog
    for select to anon, authenticated using (is_available);
create policy cosmetic_inventory_select_own on public.cosmetic_inventory
    for select to authenticated using ((select auth.uid()) = user_id);
create policy reward_catalog_read on public.reward_catalog
    for select to authenticated using (is_available);
create policy reward_grants_select_own on public.reward_grants
    for select to authenticated using ((select auth.uid()) = user_id);

grant usage on schema public to anon, authenticated;
revoke all on public.profiles, public.profile_preferences, public.habits,
    public.habit_completions, public.daily_snapshots, public.daily_snapshot_entries,
    public.progression_events, public.achieved_milestones, public.village_buildings,
    public.cosmetic_inventory, public.characters, public.character_equipment,
    public.reward_catalog, public.reward_grants
    from anon, authenticated;
revoke all on public.cosmetic_catalog from anon, authenticated;

grant select, insert, update on public.profiles to authenticated;
grant select, insert, update, delete on public.profile_preferences to authenticated;
grant select, insert, update on public.habits to authenticated;
grant select, insert, update, delete on public.habit_completions to authenticated;
grant select, insert, update, delete on public.daily_snapshots to authenticated;
grant select, insert, update, delete on public.daily_snapshot_entries to authenticated;
grant select on public.progression_events, public.achieved_milestones to authenticated;
grant select, insert, update, delete on public.village_buildings to authenticated;
grant select on public.cosmetic_catalog to anon, authenticated;
grant select on public.cosmetic_inventory, public.reward_catalog, public.reward_grants to authenticated;
grant select, insert, update, delete on public.characters, public.character_equipment to authenticated;

grant all on public.profiles, public.profile_preferences, public.habits,
    public.habit_completions, public.daily_snapshots, public.daily_snapshot_entries,
    public.progression_events, public.achieved_milestones, public.village_buildings,
    public.cosmetic_catalog, public.cosmetic_inventory, public.characters,
    public.character_equipment, public.reward_catalog, public.reward_grants
    to service_role;
