# App

- **Rol:** entry point, composition root și selectarea fluxului aplicației.
- **Fișiere:** `AplicatieHabitQuest.swift`, `FluxAplicatie.swift`, `EcranAcasa.swift`, `InitializatorProfilDemo.swift`.
- **Configurație:** [Configuration](Configuration/README.md).
- **Dependențe:** Frontend, Domain și Backend; păstrează inițializarea serviciilor și rutarea aici.
- **Puncte de intrare:** `AplicatieHabitQuest` → `FluxAplicatie` → `EcranAcasa`.

- **Reguli păstrate:** Xcode folosește referințe explicite; Habit Engine rămâne independent; nu copia configurații locale cu credențiale.
