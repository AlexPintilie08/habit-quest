import MotorObiceiuri
import SwiftUI

private struct RezultatIstoricObicei: Identifiable {
    let zi: ZiCalendaristica
    let rezultat: RezultatObiceiZi

    var id: String { "\(zi.id)-\(rezultat.rawValue)" }
}

struct EcranDetaliiObicei: View {
    let gestionar: GestionarObiceiuri
    let obiceiID: UUID

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dismiss) private var inchide
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @State private var prezintaEditarea = false
    @State private var confirmaStergerea = false
    @State private var eroareAfisata: String?

    private var obicei: Obicei? {
        gestionar.stare.obiceiuri.first { $0.id == obiceiID }
    }

    private var completari: [CompletareObicei] {
        gestionar.completari(pentru: obiceiID).sorted { $0.zi.id > $1.zi.id }
    }

    private var progresHabit: ProgresExperientaObicei? {
        MotorExperientaObiceiuri.calculeaza(din: gestionar.stare)
            .first { $0.obiceiID == obiceiID }
    }

    private var istoricRezultate: [RezultatIstoricObicei] {
        gestionar.stare.instantaneeZilnice.compactMap { instantaneu in
            guard let rezultat = instantaneu.intrari.first(where: { $0.obiceiID == obiceiID })?.rezultat,
                  [.evitat, .abatere, .ratat, .pauza].contains(rezultat) else {
                return nil
            }
            return RezultatIstoricObicei(zi: instantaneu.zi, rezultat: rezultat)
        }
        .sorted { $0.zi.id > $1.zi.id }
    }

    private var numarCompletariNegative: Int {
        istoricRezultate.filter { $0.rezultat == .evitat }.count
    }

    private var numarAbateri: Int {
        istoricRezultate.filter { $0.rezultat == .abatere }.count
    }

    var body: some View {
        Group {
            if !gestionar.poateModificaDatele {
                StareDateObiceiuri(
                    mesaj: gestionar.mesajEroare,
                    reincearca: { gestionar.reincearcaIncarcarea() }
                )
            } else if let obicei {
                formular(obicei)
            } else {
                StareContinut(
                    "Obiceiul nu mai este disponibil",
                    pictograma: "checklist"
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(culori.fundalPrincipal)
        .navigationTitle(obicei?.nume ?? "Detalii obicei")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $prezintaEditarea) {
            NavigationStack {
                if let obicei {
                    EcranAdaugaObicei(gestionar: gestionar, obicei: obicei)
                } else {
                    StareContinut(
                        "Obiceiul nu mai este disponibil",
                        pictograma: "checklist"
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(culori.fundalPrincipal)
                    .presentationBackground(culori.fundalPrincipal)
                }
            }
        }
        .confirmationDialog(
            "Ștergi definitiv acest obicei?",
            isPresented: $confirmaStergerea,
            titleVisibility: .visible
        ) {
            Button("Șterge definitiv", role: .destructive) {
                stergeObiceiul()
            }
            Button("Anulează", role: .cancel) {}
        } message: {
            Text("Obiceiul și toate completările sale vor fi șterse.")
        }
        .alertaOperatie("Modificarea nu a putut fi salvată", mesaj: $eroareAfisata)
    }

    private func formular(_ obicei: Obicei) -> some View {
        Form {
            Section("Obiectiv") {
                LabeledContent(
                    "Valoare",
                    value: "\(obicei.obiectiv) \(obicei.unitate.denumire(pentru: obicei.obiectiv))"
                )
                LabeledContent("Frecvență", value: descriereFrecventa(obicei.frecventa))
                LabeledContent("Stare") {
                    Text(obicei.esteActiv ? "Activ" : "Arhivat")
                        .foregroundStyle(
                            obicei.esteActiv ? culori.progres : culori.textSecundar
                        )
                }
            }
            .listRowBackground(culori.suprafataSecundara)

            Section("Gestionare") {
                Button {
                    prezintaEditarea = true
                } label: {
                    Label("Editează", systemImage: "pencil")
                }
                .accessibilityHint("Deschide formularul pentru modificarea obiceiului.")
                .accessibilityIdentifier("editeaza-obicei")

                Button {
                    seteazaArhivarea(!obicei.esteActiv)
                } label: {
                    Label(
                        obicei.esteActiv ? "Arhivează" : "Reactivează",
                        systemImage: obicei.esteActiv ? "archivebox" : "arrow.uturn.backward"
                    )
                }
                .accessibilityHint(obicei.esteActiv ? "Ascunde obiceiul din lista Azi și păstrează istoricul." : "Readuce obiceiul în lista Azi, păstrând istoricul.")
                .accessibilityIdentifier(
                    obicei.esteActiv ? "arhiveaza-obicei" : "reactiveaza-obicei"
                )

                Button(role: .destructive) {
                    confirmaStergerea = true
                } label: {
                    Label("Șterge definitiv", systemImage: "trash")
                }
                .accessibilityHint("Șterge obiceiul și toate completările după confirmare.")
                .accessibilityIdentifier("sterge-obicei")
            }
            .listRowBackground(culori.suprafataSecundara)

            Section("Progres") {
                if obicei.tip == .pozitiv {
                    LabeledContent("Completări totale", value: "\(completari.count)")
                } else {
                    LabeledContent("Evitări înregistrate", value: "\(numarCompletariNegative)")
                    LabeledContent("Abateri înregistrate", value: "\(numarAbateri)")
                }

                if case let .saptamanala(sesiuniTinta) = obicei.frecventa {
                    LabeledContent(
                        "Săptămâna aceasta",
                        value: "\(gestionar.progresSaptamanal(pentru: obicei)) din \(sesiuniTinta)"
                    )
                }
            }
            .listRowBackground(culori.suprafataSecundara)

            Section("Experiență") {
                if let progresHabit {
                    LabeledContent("Habit XP", value: "\(progresHabit.experientaHabit)")
                    LabeledContent("Nivelul obiceiului", value: "Nivel \(progresHabit.nivel)")
                    if progresHabit.pragUrmator != nil {
                        IndicatorProgresHabitQuest(
                            valoare: progresHabit.progresUrmator,
                            titluAccesibil: "Progres spre nivelul următor pentru \(obicei.nume)",
                            valoareAccesibila: "\(progresHabit.perioadeReusite) perioade reușite; pragul următor este \(progresHabit.pragUrmator ?? 0)"
                        )
                    }
                    Text("Habit XP urmărește consecvența acestui obicei. Character XP se acordă separat la pragurile de progres.")
                        .foregroundStyle(culori.textSecundar)
                } else {
                    Text("Experiența acestui obicei nu este disponibilă.")
                        .foregroundStyle(culori.textSecundar)
                }
            }
            .listRowBackground(culori.suprafataSecundara)

            Section("Istoric") {
                if obicei.tip == .pozitiv {
                    if completari.isEmpty {
                        Text("Nu există completări încă.")
                            .foregroundStyle(culori.textSecundar)
                    } else {
                        DisclosureGroup("Completări (\(completari.count))") {
                            ForEach(completari) { completare in
                                Label(denumireData(completare.zi), systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(culori.succes)
                            }
                        }
                    }
                } else if istoricRezultate.isEmpty {
                    Text("Nu există rezultate înregistrate încă.")
                        .foregroundStyle(culori.textSecundar)
                } else {
                    DisclosureGroup("Rezultate (\(istoricRezultate.count))") {
                        ForEach(istoricRezultate) { inregistrare in
                            Label(
                                "\(denumireData(inregistrare.zi)) · \(descriereRezultat(inregistrare.rezultat))",
                                systemImage: simbolRezultat(inregistrare.rezultat)
                            )
                            .foregroundStyle(culoareRezultat(inregistrare.rezultat))
                        }
                    }
                }
            }
            .listRowBackground(culori.suprafataSecundara)
        }
        .fundalListaHabitQuest()
    }

    private func descriereFrecventa(_ frecventa: FrecventaObicei) -> String {
        switch frecventa {
        case .zilnica:
            "Zilnic"
        case let .saptamanala(sesiuniTinta):
            "Săptămânal · \(sesiuniTinta) sesiuni"
        }
    }

    private func denumireData(_ zi: ZiCalendaristica) -> String {
        guard let data = zi.data(in: .autoupdatingCurrent) else {
            return "Data indisponibilă"
        }

        return data.formatted(
            .dateTime
                .locale(Locale(identifier: "ro_RO"))
                .weekday(.wide)
                .day()
                .month(.wide)
                .year()
        ).localizedCapitalized
    }

    private func descriereRezultat(_ rezultat: RezultatObiceiZi) -> String {
        switch rezultat {
        case .evitat: "evitat"
        case .abatere: "abatere"
        case .ratat: "neîndeplinit"
        case .pauza: "pauză"
        default: "înregistrat"
        }
    }

    private func simbolRezultat(_ rezultat: RezultatObiceiZi) -> String {
        switch rezultat {
        case .evitat: "checkmark.circle.fill"
        case .abatere: "arrow.uturn.backward.circle.fill"
        case .ratat: "xmark.circle.fill"
        case .pauza: "pause.circle.fill"
        default: "circle"
        }
    }

    private func culoareRezultat(_ rezultat: RezultatObiceiZi) -> Color {
        switch rezultat {
        case .evitat: culori.succes
        case .abatere, .ratat: culori.avertisment
        case .pauza: culori.informatie
        default: culori.textSecundar
        }
    }

    private func seteazaArhivarea(_ esteActiv: Bool) {
        trateazaRezultatul(gestionar.seteazaActivitatea(esteActiv, pentru: obiceiID))
    }

    private func stergeObiceiul() {
        trateazaRezultatul(gestionar.stergeObicei(obiceiID))
    }

    private func trateazaRezultatul(_ rezultat: Result<Void, EroareOperatieObicei>) {
        switch rezultat {
        case .success:
            FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
            inchide()
        case .failure(let eroare):
            FeedbackHabitQuest.reda(.eroare, activ: vibratiiActive)
            eroareAfisata = mesaj(pentru: eroare)
            gestionar.curataMesajulDeEroare()
        }
    }

    private func mesaj(pentru eroare: EroareOperatieObicei) -> String {
        switch eroare {
        case .numeGol:
            "Introdu un nume pentru obicei."
        case .numePreaLung:
            "Numele poate avea cel mult 60 de caractere."
        case .obiectivInvalid:
            "Introdu un obiectiv numeric valid."
        case .frecventaInvalida:
            "Alege între una și șapte sesiuni pe săptămână."
        case .obiceiInexistent:
            "Obiceiul nu mai este disponibil."
        case .persistentaIndisponibila, .salvareEsuata:
            gestionar.mesajEroare ?? "Modificarea nu a putut fi salvată. Încearcă din nou."
        }
    }
}

struct EcranObiceiuriArhivate: View {
    let gestionar: GestionarObiceiuri

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dynamicTypeSize) private var marimeText
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @State private var eroareAfisata: String?

    var body: some View {
        Group {
            if !gestionar.poateModificaDatele {
                StareDateObiceiuri(
                    mesaj: gestionar.mesajEroare,
                    reincearca: { gestionar.reincearcaIncarcarea() }
                )
            } else if gestionar.obiceiuriArhivate.isEmpty {
                StareContinut("Niciun obicei arhivat", pictograma: "archivebox")
            } else {
                List {
                    ForEach(gestionar.obiceiuriArhivate) { obicei in
                        randArhivat(obicei)
                    }
                }
                .listStyle(.insetGrouped)
                .listRowSpacing(SpatiiHabitQuest.compact)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fundalListaHabitQuest()
        .navigationTitle("Arhivate")
        .alertaOperatie("Modificarea nu a putut fi salvată", mesaj: $eroareAfisata)
    }

    private func randArhivat(_ obicei: Obicei) -> some View {
        let aspect = marimeText.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: SpatiiHabitQuest.compact))
            : AnyLayout(HStackLayout(spacing: SpatiiHabitQuest.normal))

        return aspect {
            NavigationLink {
                EcranDetaliiObicei(gestionar: gestionar, obiceiID: obicei.id)
            } label: {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact / 2) {
                    Text(obicei.nume)
                        .font(TipografieHabitQuest.accent)
                        .foregroundStyle(culori.textPrincipal)
                    Text(descriereObiectiv(obicei))
                        .font(TipografieHabitQuest.secundar)
                        .foregroundStyle(culori.textSecundar)
                }
                .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                reactiveaza(obicei)
            } label: {
                Label("Reactivează", systemImage: "arrow.uturn.backward")
                    .frame(minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("reactiveaza-\(obicei.id.uuidString)")
        }
        .padding(.vertical, SpatiiHabitQuest.compact / 2)
        .listRowBackground(culori.suprafataSecundara)
    }

    private func reactiveaza(_ obicei: Obicei) {
        switch gestionar.seteazaActivitatea(true, pentru: obicei.id) {
        case .success:
            FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
        case .failure(let eroare):
            FeedbackHabitQuest.reda(.eroare, activ: vibratiiActive)
            eroareAfisata = gestionar.mesajEroare ?? mesaj(pentru: eroare)
            gestionar.curataMesajulDeEroare()
        }
    }

    private func mesaj(pentru eroare: EroareOperatieObicei) -> String {
        switch eroare {
        case .obiceiInexistent:
            "Obiceiul nu mai este disponibil."
        case .persistentaIndisponibila, .salvareEsuata:
            "Obiceiul nu a putut fi reactivat. Încearcă din nou."
        case .numeGol, .numePreaLung, .obiectivInvalid, .frecventaInvalida:
            "Obiceiul nu a putut fi reactivat. Încearcă din nou."
        }
    }
}
