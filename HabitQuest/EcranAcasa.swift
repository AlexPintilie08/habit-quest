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

    var body: some View {
        TabView(selection: $filaSelectata) {
            NavigationStack {
                EcranToday(gestionar: gestionarObiceiuri)
            }
            .tabItem {
                Label("Azi", systemImage: "checklist")
            }
            .tag(FilaAcasa.today)

            NavigationStack {
                paginaSat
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
                paginaJourney
                    .navigationTitle("Journey")
            }
                .tabItem {
                    Label(
                        "Journey",
                        systemImage: filaSelectata == .journey ? "map.fill" : "map"
                    )
                }
                .tag(FilaAcasa.journey)

            EcranPersonaj(esteActiv: filaSelectata == .character)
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
        .animation(nil, value: filaSelectata == .character)
        .tint(
            filaSelectata == .journey
                ? culori.accentChihlimbar
                : culori.actiune
        )
        .background(culori.fundalPrincipal.ignoresSafeArea())
    }

    private var paginaSat: some View {
        GeometryReader { geometrie in
            let inaltimeImagine = min(
                min(geometrie.size.height * 0.48, 360),
                max(0, geometrie.size.width - SpatiiHabitQuest.margineEcran * 2) * 1402 / 1122
            )

            VStack(spacing: SpatiiHabitQuest.sectiune) {
                Spacer(minLength: 0)

                Image("IlustratieSatPastoral")
                    .resizable()
                    .scaledToFit()
                    .frame(width: inaltimeImagine * 1122 / 1402, height: inaltimeImagine)
                    .accessibilityHidden(true)

                Text("Aici va creste satul tau")
                    .font(TipografieHabitQuest.subtitlu)
                    .foregroundStyle(culori.textSecundar)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(culori.fundalPrincipal)
        }
    }

    private var paginaJourney: some View {
        StareContinut(
            "Harta va aparea aici",
            pictograma: "map"
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(culori.fundalPrincipal)
    }
}
