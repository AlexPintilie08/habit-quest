# Domain

- **Rol:** modele și reguli de produs separate de compoziția UI și transportul cloud.
- **Structură:** `HabitEngine/` este pachet Swift independent; `Character/` conține modelele locale și regulile echipamentului.
- **Dependențe:** evită dependența domainului de ecrane sau de clientul Supabase.
