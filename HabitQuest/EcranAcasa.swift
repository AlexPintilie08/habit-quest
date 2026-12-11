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

    @State private var filaSelectata = FilaAcasa.today
    @State private var gestionarObiceiuri = GestionarObiceiuri()
    @State private var motorProgresie = MotorProgresie()
    @State private var personaj = StocarePersonaj.incarca()

    var body: some View {
        TabView(selection: $filaSelectata) {
            NavigationStack {
                EcranToday(gestionar: gestionarObiceiuri, progresie: motorProgresie)
            }
            .tabItem {
                Label("Azi", systemImage: "checklist")
            }
            .tag(FilaAcasa.today)

            NavigationStack {
                EcranSatProgresie(
                    progresie: motorProgresie,
                    gestionar: gestionarObiceiuri,
                    personaj: personaj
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
                    progresie: motorProgresie,
                    stareObiceiuri: gestionarObiceiuri.stare,
                    personaj: personaj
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
                personaj: $personaj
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

            EcranSetari(gestionar: gestionarObiceiuri)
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
