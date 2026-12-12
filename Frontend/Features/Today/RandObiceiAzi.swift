import MotorObiceiuri
import SwiftUI

struct RandObiceiAzi: View {
    let obicei: Obicei
    let gestionar: GestionarObiceiuri
    let esteCompletat: Bool
    let actiuneCompletare: () -> Void
    let rezultatZi: RezultatObiceiZi
    let progres: ProgresExperientaObicei?
    let actiuneRezultat: (RezultatObiceiZi) -> Void

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true

    private var pictograma: PictogramaObiceiAzi {
        PictogramaObiceiAzi.pentru(obicei.nume)
    }

    private var culoarePictograma: Color {
        pictograma.culoare ?? culori.textSecundar
    }

    var body: some View {
        HStack(spacing: SpatiiHabitQuest.normal) {
            NavigationLink {
                EcranDetaliiObicei(gestionar: gestionar, obiceiID: obicei.id)
            } label: {
                HStack(spacing: SpatiiHabitQuest.normal) {
                    Image(systemName: pictograma.simbol)
                        .font(.system(size: 19, weight: .semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(culoarePictograma)
                        .frame(width: 44, height: 44)
                        .background(
                            culoarePictograma.opacity(0.13),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                        Text(obicei.nume)
                            .font(TipografieHabitQuest.accent)
                            .foregroundStyle(culori.textPrincipal)

                        Text(descriereObiectiv(obicei))
                            .font(TipografieHabitQuest.secundar)
                            .foregroundStyle(culori.textSecundar)

                        if case let .saptamanala(sesiuniTinta) = obicei.frecventa {
                            Text("Progres săptămânal: \(gestionar.progresSaptamanal(pentru: obicei))/\(sesiuniTinta)")
                                .font(TipografieHabitQuest.detaliu)
                                .foregroundStyle(culori.textSecundar)
                        }

                        if let progres {
                            progresObicei(progres)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima, alignment: .leading)
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)

            if obicei.tip == .negativ {
                Menu {
                    Button("Am evitat obiceiul", systemImage: "checkmark.circle") {
                        actiuneRezultat(.evitat)
                    }
                    Button("Am avut o abatere", systemImage: "arrow.uturn.backward.circle") {
                        actiuneRezultat(.abatere)
                    }
                    if rezultatZi != .inAsteptare {
                        Button("Șterge înregistrarea", systemImage: "xmark.circle") {
                            actiuneRezultat(.inAsteptare)
                        }
                    }
                } label: {
                    Label(titluRezultat, systemImage: simbolRezultat)
                        .font(TipografieHabitQuest.detaliu.weight(.semibold))
                        .foregroundStyle(culoareRezultat)
                        .frame(minWidth: SpatiiHabitQuest.zonaInteractivaMinima, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Înregistrează rezultatul pentru \(obicei.nume)")
                .accessibilityValue(titluRezultat)
                .accessibilityIdentifier("rezultat-\(obicei.id.uuidString)")
            } else {
                Button(action: actiuneCompletare) {
                Image(systemName: esteCompletat ? "checkmark.circle.fill" : "circle")
                    .font(TipografieHabitQuest.subtitlu)
                    .foregroundStyle(esteCompletat ? culori.progres : culori.textSecundar)
                    .contentTransition(animatiiActive && !reduceMiscarea ? .symbolEffect(.replace) : .identity)
                    .animation(animatiiActive && !reduceMiscarea ? MiscareHabitQuest.scurta : nil, value: esteCompletat)
                    .frame(
                        minWidth: SpatiiHabitQuest.zonaInteractivaMinima,
                        minHeight: SpatiiHabitQuest.zonaInteractivaMinima
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                esteCompletat ? "Anulează completarea pentru \(obicei.nume)" : "Marchează \(obicei.nume) ca realizat"
            )
            .accessibilityValue(esteCompletat ? "Realizat astăzi" : "Nerealizat")
            .accessibilityIdentifier("completare-\(obicei.id.uuidString)")
            }
        }
        .padding(.vertical, SpatiiHabitQuest.mic)
        .listRowBackground(culori.suprafataSecundara)
    }

    private var titluRezultat: String {
        switch rezultatZi {
        case .evitat: "Evitata"
        case .abatere: "Abatere"
        default: "Noteaza"
        }
    }

    private var simbolRezultat: String {
        switch rezultatZi {
        case .evitat: "checkmark.circle.fill"
        case .abatere: "arrow.uturn.backward.circle.fill"
        default: "ellipsis.circle"
        }
    }

    private var culoareRezultat: Color {
        switch rezultatZi {
        case .evitat: culori.progres
        case .abatere: culori.avertisment
        default: culori.textSecundar
        }
    }

    @ViewBuilder
    private func progresObicei(_ progres: ProgresExperientaObicei) -> some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
            HStack {
                Text("Nivel \(progres.nivel) · \(progres.experientaHabit) XP")
                Spacer(minLength: SpatiiHabitQuest.mic)
                if let pragUrmator = progres.pragUrmator {
                    Text("\(progres.perioadeReusite)/\(pragUrmator)")
                        .monospacedDigit()
                } else {
                    Text("Maxim")
                }
            }
            .font(TipografieHabitQuest.detaliu.monospacedDigit())
            .foregroundStyle(culori.textSecundar)

            if progres.pragUrmator != nil {
                ProgressView(value: progres.progresUrmator)
                    .tint(culori.actiune)
                    .animation(
                        animatiiActive && !reduceMiscarea ? MiscareHabitQuest.scurta : nil,
                        value: progres.perioadeReusite
                    )
                    .accessibilityLabel("Progres spre nivelul următor pentru \(obicei.nume)")
                    .accessibilityValue("\(progres.perioadeReusite) din \(progres.pragUrmator ?? 0) perioade reușite")
            }
        }
    }
}

private struct PictogramaObiceiAzi {
    let simbol: String
    let culoare: Color?

    static func pentru(_ nume: String) -> Self {
        let numeNormalizat = nume.folding(
            options: [.diacriticInsensitive, .caseInsensitive],
            locale: Locale(identifier: "ro_RO")
        )

        if numeNormalizat.contains("apa") || numeNormalizat.contains("hidrat") {
            return Self(simbol: "drop.fill", culoare: .blue)
        }
        if ["miscare", "sport", "alerg"].contains(where: { numeNormalizat.contains($0) }) {
            return Self(simbol: "figure.run", culoare: .orange)
        }
        if ["cit", "lect", "carte"].contains(where: { numeNormalizat.contains($0) }) {
            return Self(simbol: "book.closed.fill", culoare: .green)
        }
        if numeNormalizat.contains("medit") {
            return Self(simbol: "brain.head.profile", culoare: .purple)
        }
        if numeNormalizat.contains("somn") || numeNormalizat.contains("dormi") {
            return Self(simbol: "moon.zzz.fill", culoare: .indigo)
        }
        if numeNormalizat.contains("telefon") || numeNormalizat.contains("ecran") {
            return Self(simbol: "hourglass", culoare: .teal)
        }
        return Self(simbol: "checklist", culoare: nil)
    }
}
