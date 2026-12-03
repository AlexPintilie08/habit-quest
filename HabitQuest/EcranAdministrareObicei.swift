import MotorObiceiuri
import SwiftUI

struct EcranDetaliiObicei: View {
    let gestionar: GestionarObiceiuri
    let obiceiID: UUID

    @Environment(\.dismiss) private var inchide
    @State private var prezintaEditarea = false
    @State private var confirmaStergerea = false
    @State private var eroareAfisata: String?

    private var obicei: Obicei? {
        gestionar.stare.obiceiuri.first { $0.id == obiceiID }
    }

    private var completari: [CompletareObicei] {
        gestionar.completari(pentru: obiceiID)
    }

    var body: some View {
        Group {
            if let obicei {
                formular(obicei)
            } else {
                ContentUnavailableView(
                    "Obiceiul nu mai este disponibil",
                    systemImage: "checklist"
                )
            }
        }
        .navigationTitle(obicei?.nume ?? "Detalii obicei")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $prezintaEditarea) {
            NavigationStack {
                if let obicei {
                    EcranAdaugaObicei(gestionar: gestionar, obicei: obicei)
                } else {
                    ContentUnavailableView(
                        "Obiceiul nu mai este disponibil",
                        systemImage: "checklist"
                    )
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
        .alert("Modificarea nu a putut fi salvată", isPresented: Binding(
            get: { eroareAfisata != nil },
            set: { if !$0 { eroareAfisata = nil } }
        )) {
            Button("OK") { eroareAfisata = nil }
        } message: {
            Text(eroareAfisata ?? "Încearcă din nou.")
        }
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
                            obicei.esteActiv ? CuloriHabitQuest.progres : .secondary
                        )
                }
            }

            Section("Progres") {
                LabeledContent("Completări totale", value: "\(completari.count)")

                if case let .saptamanala(sesiuniTinta) = obicei.frecventa {
                    LabeledContent(
                        "Săptămâna aceasta",
                        value: "\(gestionar.progresSaptamanal(pentru: obicei)) din \(sesiuniTinta)"
                    )
                }
            }

            Section("Completări") {
                if completari.isEmpty {
                    Text("Nu există completări încă.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(completari) { completare in
                        Label {
                            Text(denumireData(completare.zi))
                        } icon: {
                            Image(systemName: "checkmark.circle")
                                .foregroundStyle(CuloriHabitQuest.progres)
                        }
                    }
                }
            }

            Section("Gestionare") {
                Button {
                    prezintaEditarea = true
                } label: {
                    Label("Editează", systemImage: "pencil")
                }
                .accessibilityIdentifier("editeaza-obicei")

                Button {
                    seteazaArhivarea(!obicei.esteActiv)
                } label: {
                    Label(
                        obicei.esteActiv ? "Arhivează" : "Reactivează",
                        systemImage: obicei.esteActiv ? "archivebox" : "arrow.uturn.backward"
                    )
                }
                .accessibilityIdentifier(
                    obicei.esteActiv ? "arhiveaza-obicei" : "reactiveaza-obicei"
                )

                Button(role: .destructive) {
                    confirmaStergerea = true
                } label: {
                    Label("Șterge definitiv", systemImage: "trash")
                }
                .accessibilityIdentifier("sterge-obicei")
            }
        }
        .scrollContentBackground(.hidden)
        .background(CuloriHabitQuest.fundalPrincipal)
        .tint(CuloriHabitQuest.actiune)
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

    private func seteazaArhivarea(_ esteActiv: Bool) {
        switch gestionar.seteazaActivitatea(esteActiv, pentru: obiceiID) {
        case .success:
            inchide()
        case .failure(let eroare):
            eroareAfisata = mesaj(pentru: eroare)
            gestionar.curataMesajulDeEroare()
        }
    }

    private func stergeObiceiul() {
        switch gestionar.stergeObicei(obiceiID) {
        case .success:
            inchide()
        case .failure(let eroare):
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

    @State private var eroareAfisata: String?

    var body: some View {
        Group {
            if gestionar.obiceiuriArhivate.isEmpty {
                ContentUnavailableView(
                    "Niciun obicei arhivat",
                    systemImage: "archivebox",
                    description: Text("Obiceiurile arhivate vor apărea aici.")
                )
            } else {
                List {
                    ForEach(gestionar.obiceiuriArhivate) { obicei in
                        HStack(spacing: 12) {
                            NavigationLink {
                                EcranDetaliiObicei(gestionar: gestionar, obiceiID: obicei.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(obicei.nume)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text(descriereObiectiv(obicei))
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)

                            Button {
                                reactiveaza(obicei)
                            } label: {
                                Label("Reactivează", systemImage: "arrow.uturn.backward")
                            }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier("reactiveaza-\(obicei.id.uuidString)")
                        }
                        .padding(.vertical, SpatiiHabitQuest.compact / 2)
                        .listRowBackground(CuloriHabitQuest.suprafataSecundara)
                    }
                }
                .listStyle(.insetGrouped)
                .listRowSpacing(SpatiiHabitQuest.compact)
                .scrollContentBackground(.hidden)
                .background(CuloriHabitQuest.fundalPrincipal)
            }
        }
        .navigationTitle("Arhivate")
        .tint(CuloriHabitQuest.actiune)
        .alert("Modificarea nu a putut fi salvată", isPresented: Binding(
            get: { eroareAfisata != nil },
            set: { if !$0 { eroareAfisata = nil } }
        )) {
            Button("OK") { eroareAfisata = nil }
        } message: {
            Text(eroareAfisata ?? "Încearcă din nou.")
        }
    }

    private func reactiveaza(_ obicei: Obicei) {
        switch gestionar.seteazaActivitatea(true, pentru: obicei.id) {
        case .success:
            break
        case .failure(let eroare):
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
