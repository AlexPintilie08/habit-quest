# Habit Quest

Habit Quest este o aplicație nativă iOS în SwiftUI pentru gestionarea obiceiurilor, cu progres și suprafețe RPG conectate la activitatea utilizatorului. Aplicația păstrează persistența locală offline-first și folosește Supabase pentru serviciile cloud implementate incremental.

## Structura repository-ului

- [`App/`](App/README.md) — entry point, composition root și configurația bundle-ului.
- [`Frontend/`](Frontend/README.md) — ecrane organizate pe feature-uri și componente comune.
- [`Domain/`](Domain/README.md) — Habit Engine independent și domeniul Character.
- [`Backend/`](Backend/README.md) — integrarea client-side Supabase.
- [`Rendering/`](Rendering/README.md) — randerele Character și prototipul scenei World.
- [`Resources/`](Resources/README.md) — catalogul activ, sunete și ilustrații legacy.
- [`Tests/`](Tests/README.md) — teste XCTest ale aplicației; testele Habit Engine rămân în package.
- [`Scripts/`](Scripts/README.md) — unelte de deployment local.
- [`supabase/`](supabase/README.md) — migrări și teste SQL server-side, la rădăcina repository-ului.

Mutarea fișierelor păstrează targetul iOS unic și nu schimbă API-urile, fluxurile sau schema Supabase.
