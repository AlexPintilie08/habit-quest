-- Adaugă metadate generate de server și relații de ownership pentru sync.
-- Nu șterge date și păstrează rândurile istorice.

alter table public.profiles
    add column revision bigint not null default 1 check (revision > 0);
alter table public.profile_preferences
    add column revision bigint not null default 1 check (revision > 0);
alter table public.habits
    add column revision bigint not null default 1 check (revision > 0);
alter table public.habit_completions
    add column deleted_at timestamptz,
    add column updated_at timestamptz not null default now(),
    add column revision bigint not null default 1 check (revision > 0);
alter table public.daily_snapshots
    add column revision bigint not null default 1 check (revision > 0);
alter table public.daily_snapshot_entries
    add column updated_at timestamptz not null default now(),
    add column revision bigint not null default 1 check (revision > 0);
alter table public.village_buildings
    add column revision bigint not null default 1 check (revision > 0);
alter table public.characters
    add column revision bigint not null default 1 check (revision > 0);
alter table public.character_equipment
    add column revision bigint not null default 1 check (revision > 0);

-- Împiedică snapshot-urile și evenimentele să indice habituri ale altui cont.
alter table public.daily_snapshot_entries
    add constraint daily_snapshot_entries_user_habit_fk
    foreign key (user_id, habit_id)
    references public.habits(user_id, id)
    on delete restrict not valid;
alter table public.daily_snapshot_entries
    validate constraint daily_snapshot_entries_user_habit_fk;

alter table public.progression_events
    add constraint progression_events_user_habit_fk
    foreign key (user_id, habit_id)
    references public.habits(user_id, id)
    on delete restrict not valid;
alter table public.progression_events
    validate constraint progression_events_user_habit_fk;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    if tg_op = 'INSERT' then
        new.updated_at := pg_catalog.clock_timestamp();
        new.revision := 1;
    else
        new.updated_at := pg_catalog.clock_timestamp();
        new.revision := old.revision + 1;
    end if;
    return new;
end;
$$;

-- Metadatele de ordine nu pot fi controlate de timestamp-urile dispozitivului.
drop trigger profiles_set_updated_at on public.profiles;
drop trigger profile_preferences_set_updated_at on public.profile_preferences;
drop trigger habits_set_updated_at on public.habits;
drop trigger daily_snapshots_set_updated_at on public.daily_snapshots;
drop trigger village_buildings_set_updated_at on public.village_buildings;
drop trigger characters_set_updated_at on public.characters;
drop trigger character_equipment_set_updated_at on public.character_equipment;

create trigger profiles_sync_metadata
    before insert or update on public.profiles
    for each row execute function public.set_updated_at();
create trigger profile_preferences_sync_metadata
    before insert or update on public.profile_preferences
    for each row execute function public.set_updated_at();
create trigger habits_sync_metadata
    before insert or update on public.habits
    for each row execute function public.set_updated_at();
create trigger habit_completions_sync_metadata
    before insert or update on public.habit_completions
    for each row execute function public.set_updated_at();
create trigger daily_snapshots_sync_metadata
    before insert or update on public.daily_snapshots
    for each row execute function public.set_updated_at();
create trigger daily_snapshot_entries_sync_metadata
    before insert or update on public.daily_snapshot_entries
    for each row execute function public.set_updated_at();
create trigger village_buildings_sync_metadata
    before insert or update on public.village_buildings
    for each row execute function public.set_updated_at();
create trigger characters_sync_metadata
    before insert or update on public.characters
    for each row execute function public.set_updated_at();
create trigger character_equipment_sync_metadata
    before insert or update on public.character_equipment
    for each row execute function public.set_updated_at();

create index habits_user_updated_at_idx
    on public.habits (user_id, updated_at, id);
create index habit_completions_user_updated_at_idx
    on public.habit_completions (user_id, updated_at, id);
create index daily_snapshots_user_updated_at_idx
    on public.daily_snapshots (user_id, updated_at, id);
create index daily_snapshot_entries_user_updated_at_idx
    on public.daily_snapshot_entries (user_id, updated_at, snapshot_id, habit_id);
create index village_buildings_user_updated_at_idx
    on public.village_buildings (user_id, updated_at, habit_id);

-- Completările se anulează prin tombstone, nu prin ștergere fizică.
revoke delete on public.habit_completions from authenticated;
