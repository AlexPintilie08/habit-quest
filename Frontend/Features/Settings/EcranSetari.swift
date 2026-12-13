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
