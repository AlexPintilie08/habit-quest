-- Echipamentul poate indica doar obiecte deja acordate contului.
alter table public.character_equipment
    add constraint character_equipment_owned_item_fk
    foreign key (user_id, item_code)
    references public.cosmetic_inventory(user_id, item_code)
    on delete restrict;

create or replace function public.create_profile_for_auth_user()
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

    insert into public.cosmetic_inventory (user_id, item_code, grant_source)
    values (new.id, 'corp_aventurier', 'starter')
    on conflict (user_id, item_code) do nothing;

    return new;
end;
$$;
