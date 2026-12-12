import SwiftUI

private struct PaginaSetari<Continut: View>: View {
    @Environment(\.culoriHabitQuest) private var culori

    let titlu: LocalizedStringKey
    let continut: Continut

    init(_ titlu: LocalizedStringKey, @ViewBuilder continut: () -> Continut) {
        self.titlu = titlu
        self.continut = continut()
    }

    var body: some View {
        Form {
            continut.listRowBackground(culori.suprafataSecundara)
        }
        .fundalListaHabitQuest()
        .navigationTitle(titlu)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct EcranProfilLocal: View {
    @Environment(\.dismiss) private var inchide
    @AppStorage("numeProfilLocal") private var numeProfil: String = ""
    @State private var numeEditat = ""

    init(defaults: UserDefaults = .standard) {
        _numeProfil = AppStorage(wrappedValue: "", "numeProfilLocal", store: defaults)
    }

    private var numeCuratat: String {
        numeEditat.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        PaginaSetari("Profil local") {
            Section {
                TextField("Nume afișat", text: $numeEditat)
                    .textContentType(.nickname)
                    .textInputAutocapitalization(.words)
            } header: {
                Text("Nume")
            } footer: {
                if numeCuratat.count > 40 {
                    Text("Numele poate avea cel mult 40 de caractere.")
                } else {
                    Text("Numele apare în Setări. Poți lăsa câmpul gol pentru a folosi „Profil local”.")
                }
            }
        }
        .onAppear { numeEditat = numeProfil }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Salvează") {
                    numeProfil = numeCuratat
                    inchide()
                }
                .disabled(numeCuratat == numeProfil || numeCuratat.count > 40)
            }
        }
    }
}

struct EcranContDemo: View {
    let iesireDemo: () -> Void
    let reseteazaDemo: () -> Void
    @State private var confirmaResetare = false

    init(iesireDemo: @escaping () -> Void = {}, reseteazaDemo: @escaping () -> Void = {}) {
        self.iesireDemo = iesireDemo
        self.reseteazaDemo = reseteazaDemo
    }

    var body: some View {
        PaginaSetari("Administrare cont") {
            Section {
                LabeledContent("Mod", value: "Demo local")
                Button("Ieși din Demo", role: .destructive, action: iesireDemo)
                Button("Resetează datele demo", role: .destructive) {
                    confirmaResetare = true
                }
            } footer: {
                Text("Demo-ul funcționează local. Resetarea reface obiceiurile, istoricul, progresul și personajul fără să schimbe preferințele aplicației.")
            }

            Section {
                Button("Conectare la cont") {}
                    .disabled(true)
                Button("Schimbă adresa de e-mail") {}
                    .disabled(true)
                Button("Șterge contul", role: .destructive) {}
                    .disabled(true)
            } header: {
                Text("Indisponibil în demo")
            }
        }
        .confirmationDialog("Resetezi profilul Demo?", isPresented: $confirmaResetare, titleVisibility: .visible) {
            Button("Resetează demo-ul", role: .destructive, action: reseteazaDemo)
            Button("Anulează", role: .cancel) {}
        } message: {
            Text("Datele Demo actuale de pe acest dispozitiv vor fi înlocuite cu profilul demonstrativ inițial.")
        }
    }
}

struct EcranContAutentificat: View {
    @Environment(\.culoriHabitQuest) private var culori
    let autentificare: GestionarAutentificare

    var body: some View {
        PaginaSetari("Administrare cont") {
            Section("Cont Habit Quest") {
                LabeledContent("Email", value: autentificare.sesiune?.user.email ?? "Necunoscut")

                if let mesaj = autentificare.mesaj {
                    Text(mesaj)
                        .foregroundStyle(culori.textSecundar)
                }
            }

            Section {
                Button("Deconectare", role: .destructive) {
                    Task { await autentificare.deconecteaza() }
                }
                .disabled(autentificare.proceseaza)
            }
        }
    }
}

struct EcranAccesibilitate: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverActiv
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @Environment(\.colorSchemeContrast) private var contrastSistem
    @AppStorage("textMaritActiv", store: .standard) private var textMaritActiv = false
    @AppStorage("contrastCrescutActiv", store: .standard) private var contrastCrescutActiv = false

    var body: some View {
        PaginaSetari("Accesibilitate") {
            Section {
                Toggle("Text mai mare", isOn: $textMaritActiv)
                Toggle("Contrast crescut pentru temă", isOn: $contrastCrescutActiv)
            } header: {
                Text("În Habit Quest")
            } footer: {
                Text("Aceste opțiuni pot mări textul și contrastul în Habit Quest. Preferințele mai puternice din iOS au prioritate.")
            }

            Section("Din iOS") {
                LabeledContent("VoiceOver", value: voiceOverActiv ? "Activ" : "Inactiv")
                LabeledContent("Reducerea mișcării", value: reduceMiscarea ? "Activă" : "Inactivă")
                LabeledContent("Contrast crescut", value: contrastSistem == .increased ? "Activ" : "Inactiv")
            }
        }
    }
}

struct EcranLimba: View {
    var body: some View {
        PaginaSetari("Limbă") {
            Section {
                LabeledContent("Limba interfeței", value: "Română")
                Button("Engleză") {}
                    .disabled(true)
                    .accessibilityHint("Traducerea în engleză nu este disponibilă.")
            } footer: {
                Text("Româna este limba disponibilă în această versiune. Opțiunea de engleză este indisponibilă.")
            }
        }
    }
}

struct EcranConfidentialitate: View {
    var body: some View {
        PaginaSetari("Confidențialitate") {
            Section("Date pe dispozitiv") {
                Text("Numele profilului, preferințele, personajul și obiceiurile sunt stocate pe dispozitiv.")
                Text("Varianta demo funcționează local, fără un cont online sau sincronizare.")
            }

            Section("Fișiere și notificări") {
                Text("Exportul conține obiceiurile și istoricul lor. Tu alegi unde salvezi fișierul și cui îl trimiți.")
                Text("Mementoul zilnic este programat local, după ce îi permiți aplicației să trimită notificări.")
            }
        }
    }
}

struct EcranDespre: View {
    private var versiune: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    private var build: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
    }

    var body: some View {
        PaginaSetari("Despre Habit Quest") {
            Section("Aplicație") {
                Text("Habit Quest transformă formarea obiceiurilor într-o aventură de zi cu zi.")

                if let versiune {
                    LabeledContent("Versiune", value: versiune)
                }

                if let build {
                    LabeledContent("Build", value: build)
                }
            }

            Section("Istoricul modificărilor") {
                LabeledContent("Setări", value: "Profil local, memento, accesibilitate și gestionarea datelor")
                LabeledContent("Aspect", value: "Șase teme și accente personalizabile")
                LabeledContent("Obiceiuri", value: "Detalii, editare, arhivare și istoric")
            }
        }
    }
}

struct EcranAjutor: View {
    var body: some View {
        PaginaSetari("Ajutor și tutorial") {
            Section("Primii pași") {
                Label("În Azi, apasă + și alege obiectivul și frecvența obiceiului.", systemImage: "plus.circle")
                Label("Apasă cercul de lângă obicei pentru a marca o completare.", systemImage: "checkmark.circle")
                Label("Atinge numele obiceiului pentru detalii, istoric și editare.", systemImage: "list.bullet")
            }

            Section("Întrebări frecvente") {
                DisclosureGroup("Unde găsesc obiceiurile arhivate?") {
                    Text("Deschide Azi și apasă pictograma arhivei. De acolo poți reactiva un obicei.")
                }
                DisclosureGroup("Cum păstrez o copie a progresului?") {
                    Text("Alege Export în Setări → Date și progres. Păstrează fișierul JSON pentru a-l putea importa ulterior.")
                }
            }
        }
    }
}
