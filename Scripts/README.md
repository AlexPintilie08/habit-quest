# Scripts

- `deploy.sh` construiește, instalează și lansează pe un iPhone prin `xcrun devicectl`, fără debugger.
- `capture-visual-audit.sh` construiește o singură dată Debug și capturează ecrane reale din Simulator. Rutele de audit sunt compilate numai în Debug și folosesc un profil Demo izolat. Capturarea verifică dimensiunea PNG-ului randat și eșuează dacă Simulatorul rămâne la ecranul de lansare.
- Folosire: `./Scripts/deploy.sh <UDID-sau-numele-dispozitivului>` sau `./Scripts/capture-visual-audit.sh [UDID]`.
- Dependențe: Xcode, `xcrun simctl`, Simulator bootat și Python 3 (doar pentru alegerea automată a singurului dispozitiv bootat).
- Matricea include cele cinci taburi, Welcome, Login, habit create/detail și Character Creator în șase teme × Light/Dark, plus Azi și Character în System pentru ambele aparențe ale Simulatorului. Capturile se salvează în `../Audits/2026-12-14/production-sprint-02/`, în afara repository-ului.
- Ruta Debug acceptă `--hq-audit-id`, `--hq-audit-theme`, `--hq-audit-mode`, `--hq-audit-screen` și `--hq-audit-tab`. Folosește un ID nou pentru fiecare rundă. Nu interacționează cu ecranele și nu validează singură gesturile sau fluxurile multi-step.
