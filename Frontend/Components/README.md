# Components

- **Rol:** componente de prezentare partajate între feature-uri.
- **Fișiere:** `ComponenteProgresie.swift`, `ComponenteStare.swift` și tokenurile din `DesignSystem/`.
- **Dependențe:** SwiftUI și modelele publice folosite la formatarea progresului și a obiectivelor.
- **Limită:** păstrează componentele specifice unui singur flux în directorul feature-ului; acțiunile de retry sunt injectate din ecranul apelant.
