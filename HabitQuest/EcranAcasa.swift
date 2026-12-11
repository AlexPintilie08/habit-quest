import MotorObiceiuri
import SwiftUI

private enum FilaAcasa: Hashable {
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

    init(
        autentificare: GestionarAutentificare? = nil,
        esteDemo: Bool = false,
        iesireDemo: @escaping () -> Void = {},
        profilLocal: ProfilLocalHabitQuest
    ) {
        self.autentificare = autentificare
        self.esteDemo = esteDemo
        self.iesireDemo = iesireDemo
        self.profilLocal = profilLocal
        _gestionarObiceiuri = State(
            initialValue: GestionarObiceiuri(
                depozit: StocareObiceiuriJSON(fisier: profilLocal.fisierObiceiuri)
            )
        )
        _motorProgresie = State(initialValue: MotorProgresie(defaults: profilLocal.defaults))
        _personaj = State(initialValue: StocarePersonaj.incarca(din: profilLocal.defaults))
    }

    var body: some View {
        TabView(selection: $filaSelectata) {
            NavigationStack {
                EcranToday(
                    gestionar: gestionarObiceiuri,
                    progresie: motorProgresie,
                    personaj: personaj,
                    profilLocal: profilLocal
                )
            }
            .tabItem {
                Label("Azi", systemImage: "checklist")
            }
            .tag(FilaAcasa.today)

            NavigationStack {
                EcranSatProgresie(gestionar: gestionarObiceiuri)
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
                defaults: profilLocal.defaults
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
                defaults: profilLocal.defaults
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
        .onAppear {
            motorProgresie.reconciliaza(cu: gestionarObiceiuri.stare)
        }
        .onChange(of: gestionarObiceiuri.stare) { _, stare in
            motorProgresie.reconciliaza(cu: stare)
        }
    }
}
