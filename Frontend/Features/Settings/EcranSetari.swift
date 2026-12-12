import AVFAudio
import MotorObiceiuri
import SwiftUI

struct EcranSetari: View {
    @Environment(\.culoriHabitQuest) private var culori
    @AppStorage("numeProfilLocal") private var numeProfil: String = ""
    let gestionar: GestionarObiceiuri
    let autentificare: GestionarAutentificare?
    let esteDemo: Bool
    let iesireDemo: () -> Void
    let reseteazaDemo: () -> Void
    let defaults: UserDefaults
    let sincronizare: SincronizareSupabase?

    init(
        gestionar: GestionarObiceiuri,
        autentificare: GestionarAutentificare? = nil,
        esteDemo: Bool = false,
        iesireDemo: @escaping () -> Void = {},
        reseteazaDemo: @escaping () -> Void = {},
        defaults: UserDefaults = .standard,
        sincronizare: SincronizareSupabase? = nil
    ) {
        _numeProfil = AppStorage(wrappedValue: "", "numeProfilLocal", store: defaults)
        self.gestionar = gestionar
        self.autentificare = autentificare
        self.esteDemo = esteDemo
        self.iesireDemo = iesireDemo
        self.reseteazaDemo = reseteazaDemo
        self.defaults = defaults
        self.sincronizare = sincronizare
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Profil și cont") {
                    NavigationLink {
                        EcranProfilLocal(defaults: defaults)
                    } label: {
                        Label(numeProfil.isEmpty ? "Profil local" : numeProfil, systemImage: "person.crop.circle")
                    }
                    NavigationLink {
                        if esteDemo {
                            EcranContDemo(iesireDemo: iesireDemo, reseteazaDemo: reseteazaDemo)
                        } else if let autentificare {
                            EcranContAutentificat(autentificare: autentificare)
                        } else {
                            EcranContDemo(iesireDemo: iesireDemo)
                        }
                    } label: {
                        Label("Administrare cont", systemImage: "key")
                    }
                }
                .listRowBackground(culori.suprafataSecundara)

                Section("Preferințe") {
                    NavigationLink {
                        Form {
                            SectiuneAspect()
                        }
                        .fundalListaHabitQuest()
                        .navigationTitle("Aspect")
                    } label: {
                        Label("Aspect", systemImage: "paintpalette")
                    }
                    NavigationLink {
                        EcranSunetSiMiscare()
                    } label: {
                        Label("Sunet, vibrații și animații", systemImage: "waveform")
                    }
                    NavigationLink {
                        EcranNotificari(defaults: defaults)
                    } label: {
                        Label("Notificări", systemImage: "bell")
                    }
                    NavigationLink {
                        EcranAccesibilitate()
                    } label: {
                        Label("Accesibilitate", systemImage: "accessibility")
                    }
                    NavigationLink {
                        EcranLimba()
                    } label: {
                        Label("Limbă", systemImage: "globe")
                    }
                }
                .listRowBackground(culori.suprafataSecundara)

                Section("Date și confidențialitate") {
                    if !esteDemo, let sincronizare {
                        NavigationLink {
                            EcranSincronizareSupabase(sincronizare: sincronizare)
                        } label: {
                            Label(sincronizare.stare.titlu, systemImage: sincronizare.stare.simbol)
                        }
                    }
                    NavigationLink {
                        EcranDateLocale(gestionar: gestionar)
                    } label: {
                        Label("Date și progres", systemImage: "externaldrive")
                    }
                    NavigationLink {
                        EcranConfidentialitate()
                    } label: {
                        Label("Confidențialitate", systemImage: "hand.raised")
                    }
                }
                .listRowBackground(culori.suprafataSecundara)

                Section("Despre și ajutor") {
                    NavigationLink {
                        EcranDespre()
                    } label: {
                        Label("Despre Habit Quest", systemImage: "info.circle")
                    }
                    NavigationLink {
                        EcranAjutor()
                    } label: {
                        Label("Ajutor și tutorial", systemImage: "questionmark.circle")
                    }
                }
                .listRowBackground(culori.suprafataSecundara)
            }
            .listStyle(.insetGrouped)
            .fundalListaHabitQuest()
            .navigationTitle("Setări")
        }
    }
}

private struct EcranSincronizareSupabase: View {
    @Environment(\.culoriHabitQuest) private var culori
    let sincronizare: SincronizareSupabase

    @State private var confirmaImport = false
    @State private var confirmaRezolvare = false
    @State private var alegereRezolvare: AlegereRezolvare?

    var body: some View {
        Form {
            Section("Stare") {
                Label(sincronizare.stare.titlu, systemImage: sincronizare.stare.simbol)
                    .foregroundStyle(culori.textPrincipal)

                if let data = sincronizare.dataUltimeiSincronizari {
                    LabeledContent("Ultima sincronizare", value: data.formatted(date: .abbreviated, time: .shortened))
                }

                Button("Sincronizează acum") {
                    sincronizare.sincronizeazaAcum()
                }
            }
            .listRowBackground(culori.suprafataSecundara)

            if sincronizare.necesitaImportLocal {
                Section("Date locale existente") {
                    Text("Contul din cloud este gol. Datele locale nu vor fi atribuite automat acestui cont.")
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.textSecundar)
                    Button("Importă datele locale în cont") {
                        confirmaImport = true
                    }
                }
                .listRowBackground(culori.suprafataSecundara)
            }

            if sincronizare.areConflicte {
                Section("Rezolvarea conflictului") {
                    Text("Unele date au fost schimbate pe ambele dispozitive. Alege ce versiune să păstrezi.")
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.textSecundar)
                    Button("Păstrează datele acestui dispozitiv") {
                        alegereRezolvare = .dispozitiv
                        confirmaRezolvare = true
                    }
                    Button("Folosește datele din cloud", role: .destructive) {
                        alegereRezolvare = .cloud
                        confirmaRezolvare = true
                    }
                }
                .listRowBackground(culori.suprafataSecundara)
            }

            Section("Date sincronizate") {
                Text("Obiceiuri, completări, istoricul zilnic și pozițiile clădirilor.")
                Text("Preferințele, personalizarea personajului, inventarul, recompensele și evenimentele RPG rămân locale în această etapă.")
                    .foregroundStyle(culori.textSecundar)
            }
            .font(TipografieHabitQuest.detaliu)
            .listRowBackground(culori.suprafataSecundara)
        }
        .fundalListaHabitQuest()
        .navigationTitle("Sincronizare")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Importă datele locale?", isPresented: $confirmaImport, titleVisibility: .visible) {
            Button("Creează backup și importă") {
                Task { await sincronizare.importaDateleLocale() }
            }
            Button("Anulează", role: .cancel) {}
        } message: {
            Text("Datele vor fi asociate contului autentificat. Un backup local este păstrat înainte de import.")
        }
        .confirmationDialog("Alege versiunea de păstrat", isPresented: $confirmaRezolvare, titleVisibility: .visible) {
            Button("Păstrează acest dispozitiv") {
                Task { await sincronizare.pastreazaDateleAcestuiDispozitiv() }
            }
            Button("Înlocuiește cu datele din cloud", role: .destructive) {
                Task { await sincronizare.pastreazaDateleDinCloud() }
            }
            Button("Anulează", role: .cancel) {}
        } message: {
            Text(alegereRezolvare == .cloud
                 ? "Datele locale pentru elementele aflate în conflict vor fi înlocuite."
                 : "Datele locale vor înlocui în cloud numai elementele aflate în conflict.")
        }
    }

    private enum AlegereRezolvare: Equatable {
        case dispozitiv
        case cloud
    }
}

private struct EcranSunetSiMiscare: View {
    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("efecteSonoreActive") private var efecteSonoreActive = true
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @AppStorage("animatiiActive") private var animatiiActive = true
    @State private var playerAudio: AVAudioPlayer?
    @State private var eroareSunet = false

    var body: some View {
        Form {
            Section("Sunet și feedback") {
                Toggle("Efecte sonore", isOn: $efecteSonoreActive)
                Toggle("Vibrații", isOn: $vibratiiActive)

                Button("Testează sunetul", action: testeazaSunet)
                    .disabled(!efecteSonoreActive)

                Button("Testează vibrația") {
                    FeedbackHabitQuest.reda(.selectie, activ: vibratiiActive)
                }
                .disabled(!vibratiiActive)
            }
            .listRowBackground(culori.suprafataSecundara)

            Section {
                Toggle("Animații", isOn: $animatiiActive)
            } header: {
                Text("Mișcare")
            } footer: {
                if reduceMiscarea {
                    Text("Reducerea mișcării este activă în iOS și are prioritate.")
                }
            }
            .listRowBackground(culori.suprafataSecundara)
        }
        .fundalListaHabitQuest()
        .navigationTitle("Sunet și mișcare")
        .alert("Sunetul nu a putut fi redat", isPresented: $eroareSunet) {
            Button("OK", role: .cancel) {}
        }
    }

    private func testeazaSunet() {
        guard efecteSonoreActive else { return }
        guard let url = Bundle.main.url(forResource: "SunetTest", withExtension: "wav") else {
            afiseazaEroareSunet()
            return
        }

        do {
            let sesiune = AVAudioSession.sharedInstance()
            try sesiune.setCategory(.ambient, options: .mixWithOthers)
            try sesiune.setActive(true)

            playerAudio = try AVAudioPlayer(contentsOf: url)
            playerAudio?.volume = 0.24
            if playerAudio?.play() != true {
                afiseazaEroareSunet()
            }
        } catch {
            afiseazaEroareSunet()
        }
    }

    private func afiseazaEroareSunet() {
        playerAudio = nil
        eroareSunet = true
        FeedbackHabitQuest.reda(.eroare, activ: vibratiiActive)
    }
}

private struct SectiuneAspect: View {
    @Environment(\.culoriHabitQuest) private var culori
    @AppStorage(ModAspect.cheie) private var modAspect = ModAspect.sistem
    @AppStorage(TemaCromatica.cheie) private var tema = TemaCromatica.cloud
    @AppStorage(AccentCromatic.cheie) private var accent = AccentCromatic.automat
    @AppStorage("vibratiiActive") private var vibratiiActive = true

    var body: some View {
        Section {
            Picker("Temă", selection: $tema) {
                ForEach(TemaCromatica.allCases, id: \.self) { optiune in
                    Text(optiune.titlu).tag(optiune)
                }
            }
            .onChange(of: tema) { redaSelectie() }

            Picker("Mod", selection: $modAspect) {
                ForEach(ModAspect.allCases, id: \.self) { optiune in
                    Text(optiune.titlu).tag(optiune)
                }
            }
            .onChange(of: modAspect) { redaSelectie() }

            Picker("Accent", selection: $accent) {
                ForEach(AccentCromatic.allCases, id: \.self) { optiune in
                    Text(optiune.titlu).tag(optiune)
                }
            }
            .onChange(of: accent) { redaSelectie() }

            PrevizualizareTema()
        } header: {
            Text("Aspect")
        } footer: {
            Text("Sistem urmează modul iPhone-ului. Accentul «Din temă» se schimbă odată cu tema.")
        }
        .listRowBackground(culori.suprafataSecundara)
    }

    private func redaSelectie() {
        FeedbackHabitQuest.reda(.selectie, activ: vibratiiActive)
    }
}

private struct PrevizualizareTema: View {
    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Previzualizare")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)

            Text(culori.tema.titlu)
                .font(TipografieHabitQuest.secundar)
                .foregroundStyle(culori.textSecundar)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: SpatiiHabitQuest.sectiune) {
                    mostre
                }
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
                    mostre
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(SpatiiHabitQuest.normal)
        .background(culori.fundalPrincipal, in: RoundedRectangle(cornerRadius: SpatiiHabitQuest.normal))
        .padding(.vertical, SpatiiHabitQuest.mic)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Previzualizare temă")
        .accessibilityValue(Text(culori.tema.titlu))
    }

    private var mostre: some View {
        Group {
            Label("Acțiune", systemImage: "plus.circle")
                .foregroundStyle(culori.actiune)
            Label("Progres", systemImage: "checkmark.circle.fill")
                .foregroundStyle(culori.progres)
            Label("Atenție", systemImage: "exclamationmark.triangle")
                .foregroundStyle(culori.avertisment)
        }
        .font(TipografieHabitQuest.detaliu)
    }
}
