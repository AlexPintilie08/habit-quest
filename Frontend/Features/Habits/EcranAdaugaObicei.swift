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

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dismiss) private var inchide
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @FocusState private var campFocalizat: CampFormular?
    @State private var nume = ""
    @State private var obiectivText = "30"
    @State private var unitate = UnitateObiectiv.minute
    @State private var dificultate = DificultateObicei.usor
    @State private var categorie: CategorieObicei?
    @State private var detaliiAvansateDeschise: Bool
    @State private var tipObicei = TipObicei.pozitiv
    @State private var tipFrecventa = TipFrecventaSelectata.zilnica
    @State private var sesiuniPeSaptamana = 3
    @State private var eroareAfisata: String?

    init(gestionar: GestionarObiceiuri, obicei: Obicei? = nil) {
        self.gestionar = gestionar
        obiceiID = obicei?.id
        _nume = State(initialValue: obicei?.nume ?? "")
        _obiectivText = State(initialValue: obicei.map { String($0.obiectiv) } ?? "30")
        _unitate = State(initialValue: obicei?.unitate ?? .minute)
        _dificultate = State(initialValue: obicei?.dificultate ?? .usor)
        _categorie = State(initialValue: obicei?.categorie)
        _tipObicei = State(initialValue: obicei?.tip ?? .pozitiv)
        _detaliiAvansateDeschise = State(initialValue: obicei != nil)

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
            Section {
                TextField("Numele obiceiului", text: $nume)
                    .textInputAutocapitalization(.sentences)
                    .submitLabel(.done)
                    .focused($campFocalizat, equals: .nume)
                    .accessibilityIdentifier("camp-nume-obicei")
            } header: {
                Text("Obicei")
            } footer: {
                if eroareValidare == .numePreaLung {
                    mesajValidare("Numele poate avea cel mult 60 de caractere.")
                }
            }
            .listRowBackground(culori.suprafataSecundara)

            Section {
                DisclosureGroup(isExpanded: $detaliiAvansateDeschise) {
                    Picker("Categorie", selection: $categorie) {
                        Text("Neclasificată").tag(CategorieObicei?.none)
                        ForEach(CategorieObicei.allCases) { categorie in
                            Text(categorie.titlu).tag(Optional(categorie))
                        }
                    }
                    .pickerStyle(.menu)

                    if obiceiID == nil {
                        Picker("Dificultate", selection: $dificultate) {
                            ForEach(DificultateObicei.allCases) { nivel in
                                Text(nivel.titlu).tag(nivel)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                } label: {
                    Label("Detalii opționale", systemImage: "slider.horizontal.3")
                }
            } footer: {
                Text("Categoria leagă obiceiul de statisticile personajului. Dificultatea nu schimbă acordarea actuală a XP-ului.")
                    .foregroundStyle(culori.textSecundar)
            }
            .listRowBackground(culori.suprafataSecundara)

            Section("Tipul obiceiului") {
                Picker("Tip", selection: $tipObicei) {
                    Text("Obicei pozitiv").tag(TipObicei.pozitiv)
                    Text("Obicei de evitat").tag(TipObicei.negativ)
                }
                .pickerStyle(.menu)
            }
            .listRowBackground(culori.suprafataSecundara)

            Section {
                TextField("Valoarea obiectivului", text: $obiectivText)
                    .keyboardType(.numberPad)
                    .focused($campFocalizat, equals: .obiectiv)
                    .accessibilityIdentifier("camp-obiectiv-obicei")

                Picker("Unitate", selection: $unitate) {
                    ForEach(UnitateObiectiv.allCases) { optiune in
                        Text(optiune.titlu).tag(optiune)
                    }
                }
                .pickerStyle(.menu)
            } header: {
                Text(tipObicei == .pozitiv ? "Obiectiv per completare" : "Limită urmărită")
            } footer: {
                if eroareValidare == .obiectivInvalid {
                    mesajValidare("Introdu o valoare validă pentru unitatea selectată.")
                } else if tipObicei == .negativ {
                    Text("Notezi manual dacă ai evitat obiceiul sau a apărut o abatere.")
                        .foregroundStyle(culori.textSecundar)
                } else {
                    Text("O completare înregistrează atingerea obiectivului o dată.")
                        .foregroundStyle(culori.textSecundar)
                }
            }
            .listRowBackground(culori.suprafataSecundara)

            Section("Frecvență") {
                Picker("Frecvență", selection: $tipFrecventa) {
                    Text("Zilnic").tag(TipFrecventaSelectata.zilnica)
                    Text("Săptămânal").tag(TipFrecventaSelectata.saptamanala)
                }
                .pickerStyle(.menu)

                if tipFrecventa == .saptamanala {
                    Stepper(value: $sesiuniPeSaptamana, in: 1...7) {
                        Text(sesiuniPeSaptamana == 1 ? "O sesiune pe săptămână" : "\(sesiuniPeSaptamana) sesiuni pe săptămână")
                    }
                }
            }
            .listRowBackground(culori.suprafataSecundara)
        }
        .fundalListaHabitQuest()
        .presentationBackground(culori.fundalPrincipal)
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
        .alertaOperatie("Obiceiul nu a putut fi salvat", mesaj: $eroareAfisata)
        .task {
            guard obiceiID == nil else { return }
            campFocalizat = .nume
        }
    }

    private func mesajValidare(_ mesaj: LocalizedStringKey) -> some View {
        Label(mesaj, systemImage: "exclamationmark.circle")
            .font(TipografieHabitQuest.detaliu)
            .foregroundStyle(culori.eroare)
    }

    private func salveazaObiceiul() {
        if let obiceiID {
            let rezultat = gestionar.editeazaObicei(
                obiceiID,
                nume: nume,
                obiectiv: Int(obiectivText),
                unitate: unitate,
                frecventa: frecventa,
                categorie: categorie,
                tip: tipObicei
            )
            trateazaRezultatul(rezultat)
        } else {
            let rezultat = gestionar.creeazaObicei(
                nume: nume,
                obiectiv: Int(obiectivText),
                unitate: unitate,
                frecventa: frecventa,
                dificultate: dificultate,
                categorie: categorie,
                tip: tipObicei
            )
            trateazaRezultatul(rezultat)
        }
    }

    private func trateazaRezultatul<T>(_ rezultat: Result<T, EroareOperatieObicei>) {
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
