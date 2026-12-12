import SwiftUI

struct PanouEchipamentPersonaj: View {
    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dynamicTypeSize) private var marimeText

    @Binding var personaj: Personaj
    var coduriObiecteDetinute: Set<String>? = nil
    @Environment(\.dismiss) private var inchide
    @State private var slotSelectat: SlotEchipament?

    private let grupuri = [
        GrupEchipament(id: "corp", titlu: "Corp si cap", sloturi: [.corp, .par, .casca]),
        GrupEchipament(id: "haine", titlu: "Armura si haine", sloturi: [.armura, .manusi, .pantaloni, .mantie, .incaltaminte]),
        GrupEchipament(id: "arme", titlu: "Arme si accesorii", sloturi: [.armaPrincipala, .armaSecundara, .accesoriu])
    ]

    var body: some View {
        NavigationStack {
            List {
                ForEach(grupuri) { grup in
                    Section(grup.titlu) {
                        ForEach(grup.sloturi) { slot in
                            Button {
                                slotSelectat = slot
                            } label: {
                                HStack(spacing: SpatiiHabitQuest.normal) {
                                    let asezare = marimeText.isAccessibilitySize
                                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: SpatiiHabitQuest.compact))
                                        : AnyLayout(HStackLayout(spacing: SpatiiHabitQuest.compact))

                                    asezare {
                                        Label(slot.titlu, systemImage: slot.simbol)
                                            .foregroundStyle(culori.textPrincipal)
                                            .frame(maxWidth: .infinity, alignment: .leading)

                                        Text(numeEchipat(in: slot))
                                            .font(TipografieHabitQuest.secundar)
                                            .foregroundStyle(culori.textSecundar)
                                    }

                                    Image(systemName: "chevron.right")
                                        .font(TipografieHabitQuest.detaliu.weight(.semibold))
                                        .foregroundStyle(culori.textSecundar)
                                        .accessibilityHidden(true)
                                }
                                .frame(minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Deschide obiectele disponibile pentru \(slot.titlu)")
                            .listRowBackground(culori.suprafataSecundara)
                        }
                    }
                }
            }
            .fundalListaHabitQuest()
            .navigationTitle("Echipament")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gata") {
                        inchide()
                    }
                }
            }
            .sheet(item: $slotSelectat) { slot in
                SelectorEchipament(
                    slot: slot,
                    personaj: personaj,
                    coduriObiecteDetinute: coduriObiecteDetinute,
                    laEchipare: { obiect in
                        guard coduriObiecteDetinute?.contains(obiect.id) ?? true else { return false }
                        return OperatiiEchipare.echipeaza(obiect, pe: &personaj)
                    },
                    laDezechipare: {
                        OperatiiEchipare.dezechipeaza(din: slot, dePe: &personaj)
                    }
                )
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func numeEchipat(in slot: SlotEchipament) -> String {
        if slot == .par {
            return personaj.aspect.nuantaPar.titlu
        }

        if let obiect = personaj.echipament.obiect(in: slot) {
            return CatalogEchipament.obiect(cu: obiect.identificatorObiect)?.nume
                ?? "Obiect indisponibil"
        }

        if slot == .accesoriu || slot == .armaSecundara {
            return "Liber"
        }

        return "Ilustratia de baza"
    }
}

private struct GrupEchipament: Identifiable {
    let id: String
    let titlu: String
    let sloturi: [SlotEchipament]
}
