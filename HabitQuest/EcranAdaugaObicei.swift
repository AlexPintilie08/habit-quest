import MotorObiceiuri
import SwiftUI

private enum TipFrecventaSelectata: String, CaseIterable, Identifiable {
    case zilnica
    case saptamanala

    var id: Self { self }
}

private enum CampFormular: Hashable {
    case nume
    case obiectiv
}

struct EcranAdaugaObicei: View {
    let gestionar: GestionarObiceiuri
    let obiceiID: UUID?

    @Environment(\.dismiss) private var inchide
    @FocusState private var campFocalizat: CampFormular?
    @State private var nume = ""
    @State private var obiectivText = "30"
    @State private var unitate = UnitateObiectiv.minute
    @State private var tipFrecventa = TipFrecventaSelectata.zilnica
    @State private var sesiuniPeSaptamana = 3
    @State private var eroareAfisata: String?

    init(gestionar: GestionarObiceiuri, obicei: Obicei? = nil) {
        self.gestionar = gestionar
        obiceiID = obicei?.id
        _nume = State(initialValue: obicei?.nume ?? "")
        _obiectivText = State(initialValue: obicei.map { String($0.obiectiv) } ?? "30")
        _unitate = State(initialValue: obicei?.unitate ?? .minute)

        if case let .saptamanala(sesiuniTinta)? = obicei?.frecventa {
            _tipFrecventa = State(initialValue: .saptamanala)
            _sesiuniPeSaptamana = State(initialValue: sesiuniTinta)
        } else {
            _tipFrecventa = State(initialValue: .zilnica)
            _sesiuniPeSaptamana = State(initialValue: 3)
        }
    }

    private var frecventa: FrecventaObicei {
        switch tipFrecventa {
        case .zilnica:
            .zilnica
        case .saptamanala:
            .saptamanala(sesiuniTinta: sesiuniPeSaptamana)
        }
    }

    private var eroareValidare: EroareValidareObicei? {
        Obicei.valideaza(
            nume: nume,
            obiectiv: Int(obiectivText),
            unitate: unitate,
            frecventa: frecventa
        )
    }

    var body: some View {
        Form {
            Section("Obicei") {
                TextField("Numele obiceiului", text: $nume)
                    .textInputAutocapitalization(.sentences)
                    .submitLabel(.done)
                    .focused($campFocalizat, equals: .nume)
                    .accessibilityIdentifier("camp-nume-obicei")
            }

            Section {
                TextField("Valoare", text: $obiectivText)
                    .keyboardType(.numberPad)
                    .focused($campFocalizat, equals: .obiectiv)
                    .accessibilityIdentifier("camp-obiectiv-obicei")

                Picker("Unitate", selection: $unitate) {
                    ForEach(UnitateObiectiv.allCases) { optiune in
                        Text(optiune.titlu).tag(optiune)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Obiectiv per completare")
            } footer: {
                Text("O completare înregistrează atingerea obiectivului o dată.")
            }

            Section("Frecvență") {
                Picker("Frecvență", selection: $tipFrecventa) {
                    Text("Zilnic").tag(TipFrecventaSelectata.zilnica)
                    Text("Săptămânal").tag(TipFrecventaSelectata.saptamanala)
                }
                .pickerStyle(.segmented)

                if tipFrecventa == .saptamanala {
                    Stepper(value: $sesiuniPeSaptamana, in: 1...7) {
                        Text("\(sesiuniPeSaptamana) sesiuni pe săptămână")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(CuloriHabitQuest.fundalPrincipal)
        .tint(CuloriHabitQuest.actiune)
        .presentationBackground(CuloriHabitQuest.fundalPrincipal)
        .navigationTitle(obiceiID == nil ? "Obicei nou" : "Editează obiceiul")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Anulează", action: inchideFormular)
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Salvează", action: salveazaObiceiul)
                    .disabled(eroareValidare != nil || !gestionar.poateModificaDatele)
            }

            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Gata") { campFocalizat = nil }
            }
        }
        .alert("Obiceiul nu a putut fi salvat", isPresented: Binding(
            get: { eroareAfisata != nil },
            set: { if !$0 { eroareAfisata = nil } }
        )) {
            Button("OK") { eroareAfisata = nil }
        } message: {
            Text(eroareAfisata ?? "Încearcă din nou.")
        }
    }

    private func salveazaObiceiul() {
        if let obiceiID {
            let rezultat = gestionar.editeazaObicei(
                obiceiID,
                nume: nume,
                obiectiv: Int(obiectivText),
                unitate: unitate,
                frecventa: frecventa
            )
            trateazaRezultatul(rezultat)
        } else {
            let rezultat = gestionar.creeazaObicei(
                nume: nume,
                obiectiv: Int(obiectivText),
                unitate: unitate,
                frecventa: frecventa
            )
            trateazaRezultatul(rezultat)
        }
    }

    private func trateazaRezultatul<T>(_ rezultat: Result<T, EroareOperatieObicei>) {
        switch rezultat {
        case .success:
            inchide()
        case .failure(let eroare):
            eroareAfisata = mesaj(pentru: eroare)
            gestionar.curataMesajulDeEroare()
        }
    }

    private func inchideFormular() {
        campFocalizat = nil
        inchide()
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
            gestionar.mesajEroare ?? "Obiceiul nu a putut fi salvat. Încearcă din nou."
        }
    }
}
