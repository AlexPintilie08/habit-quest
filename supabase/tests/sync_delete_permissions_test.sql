begin;

do $$
begin
    if pg_catalog.has_table_privilege('authenticated', 'public.daily_snapshots', 'delete')
       or pg_catalog.has_table_privilege('authenticated', 'public.daily_snapshot_entries', 'delete')
       or pg_catalog.has_table_privilege('authenticated', 'public.village_buildings', 'delete')
       or pg_catalog.has_table_privilege('authenticated', 'public.habit_completions', 'delete') then
        raise exception 'Un rol de aplicatie poate sterge fizic un rand sincronizabil';
    end if;
end;
$$;

rollback;
select 'Sync delete permissions passed; transaction rolled back' as result;
