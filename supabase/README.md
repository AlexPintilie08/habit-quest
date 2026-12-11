# Supabase

This directory holds the local configuration for your Supabase project, along with the migrations, functions, and seed data you add over time. Commit it to version control, but leave out local CLI state such as `.temp/` and any file with secrets, like `functions/.env`.

Run `supabase --help` to see what the CLI can do, or read the [local development guide](https://supabase.com/docs/guides/local-development).

[Supabase](https://supabase.com) is an open source Postgres development platform.

## Habit Quest iOS foundation

Aplicația folosește SDK-ul oficial `supabase-swift` 2.55.8, un client opțional și un control read-only al serviciului Auth. Habit Engine continuă să păstreze datele în JSON local. Nu sunt implementate autentificarea, schema PostgreSQL, RLS sau sincronizarea.

### Configurarea aplicației

Xcode folosește `HabitQuest/Supabase.example.xcconfig` ca bază. Creează `HabitQuest/Supabase.local.xcconfig` cu valorile reale:

```xcconfig
SUPABASE_SLASH = /
SUPABASE_URL = https:$(SUPABASE_SLASH)$(SUPABASE_SLASH)<project-ref>.supabase.co
SUPABASE_PUBLISHABLE_KEY = sb_publishable_<valoare>
```

Fișierul local este ignorat de Git. Folosește numai cheia publishable în aplicația iOS; nu introduce chei `secret`, `service_role`, parole sau tokenuri CLI.

Dacă fișierul local lipsește ori valorile sunt placeholder, `ConfiguratieSupabase.client` este `nil`. Aplicația nu face verificări cloud automat la pornire și păstrează funcționarea locală.

### Verificare read-only

`await ConfiguratieSupabase.verificaConectivitatea()` trimite `GET /auth/v1/health` cu cheia publishable. Rezultatul diferențiază configurația lipsă, lipsa rețelei și indisponibilitatea serviciului. Verificarea nu creează date sau conturi.

Linkul Supabase CLI este stare locală în `supabase/.temp/`; nu include fișierele din `.temp` în versionare. Comenzile de listare a migrărilor trebuie să specifice `--remote`; etapa 01.01 nu rulează migrări.
