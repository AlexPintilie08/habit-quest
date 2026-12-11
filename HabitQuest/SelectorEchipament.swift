import SwiftUI
import UIKit

struct SelectorEchipament: View {
    @Environment(\.culoriHabitQuest) private var culori
    @AppStorage("vibratiiActive") private var vibratiiActive = true

    let slot: SlotEchipament
    let personaj: Personaj
    var coduriObiecteDetinute: Set<String>? = nil
    let laEchipare: (DefinitieEchipament) -> Bool
    let laDezechipare: () -> Bool

    @Environment(\.dismiss) private var inchide

    private var obiecteDisponibile: [DefinitieEchipament] {
        OperatiiEchipare.obiecteCompatibile(cu: slot, pentru: personaj).filter { obiect in
            coduriObiecteDetinute?.contains(obiect.id) ?? true
        }
    }

    private var obiectEchipat: ObiectEchipat? {
        personaj.echipament.obiect(in: slot)
    }

    var body: some View {
        NavigationStack {
            List {
                if let obiectEchipat {
                    SectiuneEchipat(obiect: obiectEchipat)
                }

                Section("Obiecte disponibile") {
                    if obiecteDisponibile.isEmpty {
                        StareContinut(
                            "Niciun obiect disponibil",
                            pictograma: slot.simbol,
                            mesaj: mesajGol
                        )
                        .listRowBackground(culori.suprafataSecundara)
                    } else {
                        ForEach(obiecteDisponibile) { obiect in
                            butonObiect(obiect)
                        }
                    }
                }

                if slot.permiteDezechipare, obiectEchipat != nil {
                    Section {
                        Button("Dezechipeaza", role: .destructive) {
                            if laDezechipare() {
                                FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
                            }
                            inchide()
                        }
                        .listRowBackground(culori.suprafataSecundara)
                    }
                }
            }
            .fundalListaHabitQuest()
            .navigationTitle(slot.titlu)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Inchide") {
                        inchide()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var mesajGol: String {
        if slot == .par {
            return "Nu sunt coafuri disponibile. Poti schimba nuanta parului din panoul Aspect."
        }

        return "Obiectele pentru acest slot vor aparea aici cand vor fi adaugate in catalog."
    }

    private func butonObiect(_ obiect: DefinitieEchipament) -> some View {
        let selectat = obiectEchipat?.identificatorObiect == obiect.id

        return Button {
            if laEchipare(obiect), !selectat {
                FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
            }
            inchide()
        } label: {
            HStack(spacing: SpatiiHabitQuest.normal) {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
                    Text(obiect.nume)
                        .foregroundStyle(culori.textPrincipal)

                    if !arePrevizualizare(obiect) {
                        Label("Previzualizare indisponibila", systemImage: "eye.slash")
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                    }
                }

                Spacer()

                if selectat {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(culori.actiune)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selectat ? .isSelected : [])
        .listRowBackground(culori.suprafataSecundara)
    }

    private func arePrevizualizare(_ obiect: DefinitieEchipament) -> Bool {
        obiect.asseturiVizuale.contains {
            UIImage(named: $0.identificator) != nil
        }
    }
}

private struct SectiuneEchipat: View {
    @Environment(\.culoriHabitQuest) private var culori

    let obiect: ObiectEchipat

    private var definitie: DefinitieEchipament? {
        CatalogEchipament.obiect(cu: obiect.identificatorObiect)
    }

    var body: some View {
        Section("Echipat acum") {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
                Text(definitie?.nume ?? "Obiect indisponibil")
                    .foregroundStyle(culori.textPrincipal)

                if let definitie,
                   !definitie.asseturiVizuale.contains(where: { UIImage(named: $0.identificator) != nil }) {
                    Label("Previzualizare indisponibila", systemImage: "eye.slash")
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.textSecundar)
                }
            }
            .listRowBackground(culori.suprafataSecundara)
        }
    }
}
