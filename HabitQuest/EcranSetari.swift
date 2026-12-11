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
    let defaults: UserDefaults

    init(
        gestionar: GestionarObiceiuri,
        autentificare: GestionarAutentificare? = nil,
        esteDemo: Bool = false,
        iesireDemo: @escaping () -> Void = {},
        defaults: UserDefaults = .standard
    ) {
        _numeProfil = AppStorage(wrappedValue: "", "numeProfilLocal", store: defaults)
        self.gestionar = gestionar
        self.autentificare = autentificare
        self.esteDemo = esteDemo
        self.iesireDemo = iesireDemo
        self.defaults = defaults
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
                            EcranContDemo(iesireDemo: iesireDemo)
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
                        EcranNotificari()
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
