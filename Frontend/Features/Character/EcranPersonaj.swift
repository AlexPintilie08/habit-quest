import MotorObiceiuri
import SwiftUI

struct EcranPersonaj: View {
    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dynamicTypeSize) private var marimeText

    let esteActiv: Bool
    let progresie: MotorProgresie
    let coduriObiecteDetinute: Set<String>?

    @Binding var personaj: Personaj
    @State private var afiseazaAspect = false
    @State private var afiseazaEchipament = false
    @AppStorage("animatiiActive") private var animatiiActive = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var stareAplicatie

    init(
        esteActiv: Bool,
        progresie: MotorProgresie,
        personaj: Binding<Personaj>,
        coduriObiecteDetinute: Set<String>? = nil
    ) {
        self.esteActiv = esteActiv
        self.progresie = progresie
        _personaj = personaj
        self.coduriObiecteDetinute = coduriObiecteDetinute
    }

    private var animatiaEstePermisa: Bool {
        esteActiv && animatiiActive && !reduceMotion && stareAplicatie == .active
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: SpatiiHabitQuest.compact) {
                antet
                    .padding(.top, SpatiiHabitQuest.compact)

                Spacer(minLength: 0)

                RandarePersonaj(
                    personaj: personaj,
                    animatiePermisa: animatiaEstePermisa
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)

                Spacer(minLength: SpatiiHabitQuest.compact)

                let asezare = marimeText.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: SpatiiHabitQuest.compact))
                    : AnyLayout(HStackLayout(spacing: SpatiiHabitQuest.normal))

                asezare {
                    Button {
                        afiseazaAspect = true
                    } label: {
                        Label("Aspect", systemImage: "person.crop.circle")
                            .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                    Button {
                        afiseazaEchipament = true
                    } label: {
                        Label("Echipament", systemImage: "shield.lefthalf.filled")
                            .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }
                .padding(.bottom, SpatiiHabitQuest.normal)
            }
            .padding(.horizontal, SpatiiHabitQuest.margineEcran)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(culori.fundalPrincipal)
            .navigationTitle("Character")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        EcranStatisticiProgresie(progresie: progresie)
                    } label: {
                        Image(systemName: "chart.xyaxis.line")
                    }
                    .accessibilityLabel("Progres și realizări")
                }
            }
            .sheet(isPresented: $afiseazaAspect) {
                PanouAspectPersonaj(
                    personaj: $personaj,
                    animatiePermisa: animatiaEstePermisa
                )
            }
            .sheet(isPresented: $afiseazaEchipament) {
                PanouEchipamentPersonaj(
                    personaj: $personaj,
                    coduriObiecteDetinute: coduriObiecteDetinute
                )
            }
        }
    }

    private var antet: some View {
        VStack(spacing: SpatiiHabitQuest.mic) {
            HStack(spacing: SpatiiHabitQuest.compact) {
                Text(personaj.nume)
                    .font(TipografieHabitQuest.titlu)
                    .foregroundStyle(culori.textPrincipal)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)

                Button {
                    afiseazaAspect = true
                } label: {
                    Image(systemName: "pencil")
                        .font(TipografieHabitQuest.secundar.weight(.medium))
                        .foregroundStyle(culori.actiune)
                        .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Editeaza numele si aspectul eroului")
            }

            Label(personaj.clasa.titlu, systemImage: "shield.lefthalf.filled")
                .font(TipografieHabitQuest.secundar)
                .foregroundStyle(culori.textSecundar)

            CardProgresPersonajXP(raport: progresie.raport)
        }
        .frame(maxWidth: .infinity)
    }
}
