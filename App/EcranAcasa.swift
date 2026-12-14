import MotorObiceiuri
import SwiftUI

enum FilaAcasa: String, Hashable {
    case today
    case sat
    case journey
    case character
    case setari
}

struct EcranAcasa: View {
    @Environment(\.culoriHabitQuest) private var culori

    let autentificare: GestionarAutentificare?
    let esteDemo: Bool
    let iesireDemo: () -> Void
    let profilLocal: ProfilLocalHabitQuest

    @State private var filaSelectata = FilaAcasa.today
    @State private var gestionarObiceiuri: GestionarObiceiuri
    @State private var motorProgresie: MotorProgresie
    @State private var personaj: Personaj
    @State private var sincronizare: SincronizareSupabase?
    @State private var eroareResetareDemo: String?
    @Environment(\.scenePhase) private var scena

    init(
        autentificare: GestionarAutentificare? = nil,
        esteDemo: Bool = false,
        iesireDemo: @escaping () -> Void = {},
        profilLocal: ProfilLocalHabitQuest,
        initialTab: FilaAcasa = .today
    ) {
        self.autentificare = autentificare
        self.esteDemo = esteDemo
        self.iesireDemo = iesireDemo
        self.profilLocal = profilLocal
        _filaSelectata = State(initialValue: initialTab)
        let gestionar = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: profilLocal.fisierObiceiuri)
        )
        InitializatorProfilDemo.initializeazaDacaEsteNecesara(
            profilLocal: profilLocal,
            gestionar: gestionar
        )
        _gestionarObiceiuri = State(initialValue: gestionar)
        _motorProgresie = State(initialValue: MotorProgresie(defaults: profilLocal.defaults))
        _personaj = State(initialValue: StocarePersonaj.incarca(din: profilLocal.defaults))
        _sincronizare = State(initialValue: SincronizareSupabase(profil: profilLocal, gestionar: gestionar))
    }

    var body: some View {
        TabView(selection: $filaSelectata) {
            NavigationStack {
                EcranToday(
                    gestionar: gestionarObiceiuri,
                    progresie: motorProgresie
                )
            }
            .tabItem {
                Label("Azi", systemImage: "checklist")
            }
            .tag(FilaAcasa.today)

            NavigationStack {
                EcranSatProgresie(
                    gestionar: gestionarObiceiuri,
                    esteActiv: filaSelectata == .sat
                )
                    .navigationTitle("Sat")
            }
                .tabItem {
                    Label(
                        "Sat",
                        systemImage: filaSelectata == .sat ? "house.fill" : "house"
                    )
                }
                .tag(FilaAcasa.sat)

            NavigationStack {
                EcranJourneyProgresie(
                    gestionar: gestionarObiceiuri,
                    personaj: personaj,
                    esteActiv: filaSelectata == .journey,
                    deschideAzi: { filaSelectata = .today }
                )
                    .navigationTitle("Journey")
            }
                .tabItem {
                    Label(
                        "Journey",
                        systemImage: filaSelectata == .journey ? "map.fill" : "map"
                    )
                }
                .tag(FilaAcasa.journey)

            EcranPersonaj(
                esteActiv: filaSelectata == .character,
                progresie: motorProgresie,
                personaj: $personaj,
                coduriObiecteDetinute: profilLocal.esteDemo
                    ? nil
                    : sincronizare?.coduriObiecteDetinute ?? []
            )
                .tabItem {
                    Label(
                        "Character",
                        systemImage: filaSelectata == .character
                            ? "person.crop.square.fill"
                            : "person.crop.square"
                    )
                }
                .tag(FilaAcasa.character)

            EcranSetari(
                gestionar: gestionarObiceiuri,
                autentificare: autentificare,
                esteDemo: esteDemo,
                iesireDemo: iesireDemo,
                reseteazaDemo: reseteazaProfilDemo,
                defaults: profilLocal.defaults,
                sincronizare: sincronizare
            )
                .tabItem {
                    Label(
                        "Setări",
                        systemImage: filaSelectata == .setari ? "gearshape.fill" : "gearshape"
                    )
                }
                .tag(FilaAcasa.setari)
        }
        .tint(
            filaSelectata == .journey
                ? culori.accentChihlimbar
                : culori.actiune
        )
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .defaultAppStorage(profilLocal.defaults)
        .onAppear {
            motorProgresie.reconciliaza(cu: gestionarObiceiuri.stare)
            sincronizare?.seteazaAplicareaPersonajului { personajNou in
                personaj = personajNou
            }
        }
        .onChange(of: personaj) { _, personajNou in
            StocarePersonaj.salveaza(personajNou, in: profilLocal.defaults)
            sincronizare?.observaSchimbareaLocalaPersonaj(personajNou)
        }
        .onChange(of: gestionarObiceiuri.stare) { _, stare in
            motorProgresie.reconciliaza(cu: stare)
            sincronizare?.observaSchimbareaLocala(stare)
        }
        .onAppear {
            Task {
                await MementoZilnic(defaults: profilLocal.defaults).sincronizeaza()
                sincronizare?.porneste()
            }
        }
        .onDisappear {
            sincronizare?.opreste()
            Task { await MementoZilnic.eliminaProgramareaLocala() }
        }
        .onChange(of: scena) { _, scenaNoua in
            if scenaNoua == .active {
                sincronizare?.sincronizeazaAcum()
            }
        }
        .alertaOperatie("Demo-ul nu a putut fi resetat", mesaj: $eroareResetareDemo)
    }

    private func reseteazaProfilDemo() {
        guard esteDemo, gestionarObiceiuri.poateModificaDatele else { return }
        let stareAnterioara = gestionarObiceiuri.stare
        do {
            try gestionarObiceiuri.importaCopia(InitializatorProfilDemo.stareInitiala())
            guard motorProgresie.reseteaza() else {
                try? gestionarObiceiuri.importaCopia(stareAnterioara)
                eroareResetareDemo = motorProgresie.mesajEroare ?? "Progresul demo nu a putut fi resetat."
                return
            }
            motorProgresie.reconciliaza(cu: gestionarObiceiuri.stare)
            personaj = Personaj()
            StocarePersonaj.salveaza(personaj, in: profilLocal.defaults)
            profilLocal.defaults.set(true, forKey: InitializatorProfilDemo.cheiePreferinta)
        } catch {
            eroareResetareDemo = gestionarObiceiuri.mesajEroare ?? "Datele demo nu au putut fi resetate."
        }
    }
}
