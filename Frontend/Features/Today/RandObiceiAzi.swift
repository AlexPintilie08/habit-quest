import MotorObiceiuri
import SwiftUI

struct RandObiceiAzi: View {
    let obicei: Obicei
    let gestionar: GestionarObiceiuri
    let esteCompletat: Bool
    var dataSelectata = Date.now
    var esteEditabil = true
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
        culori.culoarePentru(pictograma.familie)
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
                            Text("Săptămâna selectată: \(gestionar.progresSaptamanal(pentru: obicei, la: dataSelectata)) din \(sesiuniTinta)")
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

            if obicei.tip == .negativ && esteEditabil {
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
            } else if obicei.tip == .pozitiv && esteEditabil {
                Button(action: actiuneCompletare) {
                    Image(systemName: esteCompletat ? "checkmark.circle.fill" : "circle")
                    .font(TipografieHabitQuest.subtitlu)
                    .foregroundStyle(esteCompletat ? culori.succes : culori.textSecundar)
                    .contentTransition(animatiiActive && !reduceMiscarea ? .symbolEffect(.replace) : .identity)
                    .animation(MiscareHabitQuest.permisa(animatiiActive, reduceMotion: reduceMiscarea), value: esteCompletat)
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
            } else {
                let status = obicei.tip == .pozitiv
                    ? (esteCompletat ? "Completat" : "Necompletat")
                    : titluRezultat
                let simbol = obicei.tip == .pozitiv
                    ? (esteCompletat ? "checkmark.circle.fill" : "circle")
                    : simbolRezultat
                Label(status, systemImage: simbol)
                    .font(TipografieHabitQuest.detaliu.weight(.semibold))
                    .foregroundStyle(obicei.tip == .pozitiv && esteCompletat ? culori.succes : culoareRezultat)
                    .frame(minWidth: SpatiiHabitQuest.zonaInteractivaMinima, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                    .accessibilityLabel("\(status), \(obicei.nume)")
            }
        }
        .padding(.vertical, SpatiiHabitQuest.mic)
        .listRowBackground(culori.suprafataSecundara)
    }

    private var titluRezultat: String {
        switch rezultatZi {
        case .evitat: "Evitare înregistrată"
        case .abatere: "Abatere înregistrată"
        case .ratat: "Neîndeplinit"
        case .necunoscut: "Fără înregistrare"
        case .pauza: "Pauză"
        default: "În așteptare"
        }
    }

    private var simbolRezultat: String {
        switch rezultatZi {
        case .evitat: "checkmark.circle.fill"
        case .abatere: "arrow.uturn.backward.circle.fill"
        case .ratat: "xmark.circle.fill"
        case .necunoscut: "questionmark.circle"
        case .pauza: "pause.circle"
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
                IndicatorProgresHabitQuest(
                    valoare: progres.progresUrmator,
                    titluAccesibil: "Progres spre nivelul următor pentru \(obicei.nume)",
                    valoareAccesibila: "\(progres.perioadeReusite) din \(progres.pragUrmator ?? 0) perioade reușite"
                )
            }
        }
    }
}

private struct PictogramaObiceiAzi {
    let simbol: String
    let familie: FamilieCuloareObicei

    static func pentru(_ nume: String) -> Self {
        let numeNormalizat = nume.folding(
            options: [.diacriticInsensitive, .caseInsensitive],
            locale: Locale(identifier: "ro_RO")
        )

        if numeNormalizat.contains("apa") || numeNormalizat.contains("hidrat") {
            return Self(simbol: "drop.fill", familie: .hidratare)
        }
        if ["miscare", "sport", "alerg"].contains(where: { numeNormalizat.contains($0) }) {
            return Self(simbol: "figure.run", familie: .miscare)
        }
        if ["cit", "lect", "carte"].contains(where: { numeNormalizat.contains($0) }) {
            return Self(simbol: "book.closed.fill", familie: .citit)
        }
        if numeNormalizat.contains("medit") {
            return Self(simbol: "brain.head.profile", familie: .meditatie)
        }
        if numeNormalizat.contains("somn") || numeNormalizat.contains("dormi") {
            return Self(simbol: "moon.zzz.fill", familie: .somn)
        }
        if numeNormalizat.contains("telefon") || numeNormalizat.contains("ecran") {
            return Self(simbol: "hourglass", familie: .telefon)
        }
        return Self(simbol: "checklist", familie: .generala)
    }
}
