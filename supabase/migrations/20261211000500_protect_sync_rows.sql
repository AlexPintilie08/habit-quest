-- Istoricul si pozitiile se schimba prin sincronizare versionata, nu prin DELETE fizic.
revoke delete on public.daily_snapshots from authenticated;
revoke delete on public.daily_snapshot_entries from authenticated;
revoke delete on public.village_buildings from authenticated;
