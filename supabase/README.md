# Supabase

This directory holds the local configuration for your Supabase project, along with the migrations, functions, and seed data you add over time. Commit it to version control, but leave out local CLI state such as `.temp/` and any file with secrets, like `functions/.env`.

Run `supabase --help` to see what the CLI can do, or read the [local development guide](https://supabase.com/docs/guides/local-development).

[Supabase](https://supabase.com) is an open source Postgres development platform.

## Habit Quest iOS și schema cloud

Aplicația folosește SDK-ul oficial `supabase-swift` 2.55.8 și cheia publishable. Habit Engine continuă să păstreze datele local; sincronizarea nu este implementată.

### Configurarea aplicației

Xcode folosește `App/Configuration/Supabase.example.xcconfig` ca bază. Creează `App/Configuration/Supabase.local.xcconfig` cu valorile reale:

```xcconfig
SUPABASE_SLASH = /
SUPABASE_URL = https:$(SUPABASE_SLASH)$(SUPABASE_SLASH)<project-ref>.supabase.co
SUPABASE_PUBLISHABLE_KEY = sb_publishable_<valoare>
```

Fișierul local este ignorat de Git. Folosește numai cheia publishable în aplicația iOS; nu introduce chei `secret`, `service_role`, parole sau tokenuri CLI.

Dacă fișierul local lipsește ori valorile sunt placeholder, `ConfiguratieSupabase.client` este `nil`. Aplicația păstrează funcționarea locală.

### Verificare read-only

`await ConfiguratieSupabase.verificaConectivitatea()` trimite `GET /auth/v1/health` cu cheia publishable. Rezultatul diferențiază configurația lipsă, lipsa rețelei și indisponibilitatea serviciului.

## Migrări pentru schemă și RLS

`migrations/20261211000100_habit_quest_core_schema.sql` adaugă profile și preferințe, obiceiuri și completări, snapshot-uri zilnice, evenimente și milestone-uri, poziții de clădiri, personaje și echipament, catalog și inventar cosmetic, precum și catalogul și acordarea recompenselor. `migrations/20261211000200_require_owned_character_items.sql` leagă echipamentul de inventarul utilizatorului și acordă fiecărui cont nou doar corpul placeholder existent. Nu adaugă economia veche pe resurse și nu introduce recompense predefinite.

RLS este activ pe toate cele 15 tabele. Politicile filtrează datele personale prin `auth.uid()`, iar cheile externe compuse verifică proprietatea pentru completări, snapshot-uri, clădiri și evenimente sursă. Clientul poate doar citi catalogul/inventarul cosmetic și recompensele acordate; doar `service_role` poate modifica inventarul, catalogul sau acordările. `service_role` rămâne exclusiv în medii de server și nu se include în aplicația iOS.

Un trigger idempotent creează profilul și preferințele la inserarea unui utilizator nou în Auth. Ștergerea contului elimină datele acelui cont prin chei externe `ON DELETE CASCADE`. Obiceiurile folosesc `archived_at` și `deleted_at` pentru sincronizare și tombstone-uri; snapshot-urile păstrează câmpurile relevante la momentul zilei. Migrarea nu importă fișierele JSON locale.

Proiectul remote nu conținea migrări, tabele publice, politici sau conturi Auth înainte de aplicare. Migrarea a fost aplicată explicit la proiectul `cywgzgyvfcynwlcgloyt` după `--dry-run` și validarea schemei/testului într-o tranzacție anulată.

Comenzile CLI trebuie să indice explicit proiectul remote; CLI 3.6.0 folosește altfel stack-ul local:

```sh
supabase migration list --remote=cywgzgyvfcynwlcgloyt
supabase db push --dry-run --remote=cywgzgyvfcynwlcgloyt
supabase db push --remote=cywgzgyvfcynwlcgloyt --yes
supabase db query --remote=cywgzgyvfcynwlcgloyt --file supabase/tests/rls_isolation.sql --yes
```

Testul de izolare folosește două identități Auth sintetice temporare și face `ROLLBACK`; nu creează utilizatori sau mesaje email persistente. El verifică RLS pe obiceiuri, inserările cross-user, legătura completărilor cu proprietarul, accesul anonim și imposibilitatea clientului de a scrie în inventar. Testul nu înlocuiește confirmarea manuală cu două conturi reale.

## Autentificare în aplicație

Aplicația folosește Supabase Auth pentru înregistrare și conectare cu email și parolă, confirmarea adresei, resetarea parolei și restaurarea sesiunii. SDK-ul păstrează sesiunea în Keychain pe platformele Apple. Profilul cloud și preferințele sunt create idempotent de triggerul de la inserarea utilizatorului Auth; datele Habit Engine rămân locale în această etapă.

Callback-ul nativ este `habitquest://auth/callback`, înregistrat în `App/Configuration/Info.plist` și folosit pentru confirmare și recuperarea parolei. URL-ul trebuie să existe și în Auth → URL Configuration → Redirect URLs pentru proiectul Supabase. Nu dezactiva confirmarea emailului pentru a ocoli această configurare. Apple și Google rămân dezactivate până la o etapă separată cu configurarea furnizorilor și entitlements.

Contul Demo rămâne local și poate fi accesat fără conectivitate. Lipsa configurației cloud nu împiedică folosirea aplicației în Demo. Deconectarea șterge sesiunea Supabase din Keychain; nu șterge date locale sau cloud.

Datele locale Habit Engine sunt separate per profil: Demo păstrează fișierul existent `Application Support/HabitQuest/obiceiuri.json` și preferințele istorice, iar fiecare cont Auth folosește `Application Support/HabitQuest/Profiles/<uuid>/` și un domeniu UserDefaults separat. Obiceiurile, progresia și personajul folosesc spațiul profilului curent; inițializarea demonstrativă rulează numai pentru Demo și numai când acesta nu are date. Fișierul existent nu este șters și nu este importat automat într-un cont autentificat. Migrarea/importul lui rămâne o operațiune explicită pentru o etapă viitoare.

Linkul Supabase CLI este stare locală în `supabase/.temp/`; nu include fișierele din `.temp` în versionare. Comenzile pentru migrări remote trebuie să specifice `--remote` chiar și când proiectul este legat local. Migrarea 01.01 configurează clientul iOS; schema cloud din 11 decembrie 2026 este în migrările de mai sus.
