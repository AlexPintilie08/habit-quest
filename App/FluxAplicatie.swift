import MotorObiceiuri
import SwiftUI

struct FluxAplicatie: View {
    @State private var autentificare: GestionarAutentificare
    @State private var esteDemo: Bool
    @State private var introducereOmisaInSesiune = false
    @State private var configuratieAudit: ConfiguratieAuditVizuala?

    init() {
        let configuratie = ConfiguratieAuditVizuala.dinArgumente()
        _configuratieAudit = State(initialValue: configuratie)
        _esteDemo = State(initialValue: configuratie != nil)
        _autentificare = State(
            initialValue: GestionarAutentificare(client: configuratie == nil ? ConfiguratieSupabase.client : nil)
        )
    }

    var body: some View {
        let profilLocal = profilLocal
        let defaults = profilLocal?.defaults ?? .standard

        ContinutAplicatie(
            autentificare: autentificare,
            esteDemo: $esteDemo,
            introducereOmisaInSesiune: $introducereOmisaInSesiune,
            profilLocal: profilLocal,
            defaults: defaults,
            configuratieAudit: configuratieAudit
        )
            .id(profilLocal?.id ?? "sesiune")
            .defaultAppStorage(defaults)
            .onOpenURL { autentificare.gestioneazaLinkul($0) }
    }

    private var profilLocal: ProfilLocalHabitQuest? {
        if let configuratieAudit {
            return configuratieAudit.profilLocal
        }
        if let utilizatorID = autentificare.sesiune?.user.id {
            return .cont(utilizatorID)
        }
        return esteDemo ? .demo : nil
    }
}

private struct ContinutAplicatie: View {
    @Environment(\.colorScheme) private var schemaCulori
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var marimeText
    @AppStorage("textMaritActiv") private var textMaritActiv = false
    @AppStorage("contrastCrescutActiv") private var contrastCrescutActiv = false
    @AppStorage(TemaCromatica.cheie) private var tema = TemaCromatica.cloud
    @AppStorage(AccentCromatic.cheie) private var accent = AccentCromatic.automat
    @AppStorage(ModAspect.cheie) private var modAspect = ModAspect.sistem

    let autentificare: GestionarAutentificare
    @Binding var esteDemo: Bool
    @Binding var introducereOmisaInSesiune: Bool
    let profilLocal: ProfilLocalHabitQuest?
    let configuratieAudit: ConfiguratieAuditVizuala?

    init(
        autentificare: GestionarAutentificare,
        esteDemo: Binding<Bool>,
        introducereOmisaInSesiune: Binding<Bool>,
        profilLocal: ProfilLocalHabitQuest?,
        defaults: UserDefaults,
        configuratieAudit: ConfiguratieAuditVizuala?
    ) {
        self.autentificare = autentificare
        _esteDemo = esteDemo
        _introducereOmisaInSesiune = introducereOmisaInSesiune
        self.profilLocal = profilLocal
        self.configuratieAudit = configuratieAudit
        _textMaritActiv = AppStorage(wrappedValue: false, "textMaritActiv", store: .standard)
        _contrastCrescutActiv = AppStorage(wrappedValue: false, "contrastCrescutActiv", store: .standard)
        _tema = AppStorage(wrappedValue: .cloud, TemaCromatica.cheie, store: defaults)
        _accent = AppStorage(wrappedValue: .automat, AccentCromatic.cheie, store: defaults)
        _modAspect = AppStorage(wrappedValue: .sistem, ModAspect.cheie, store: defaults)
    }

    var body: some View {
        let culori = CuloriHabitQuest(
            tema: tema,
            accent: accent,
            intunecat: modAspect == .dark || (modAspect == .sistem && schemaCulori == .dark),
            contrastCrescut: contrastCrescutActiv || contrast == .increased
        )

        Group {
#if DEBUG
            if let configuratieAudit, let profilLocal {
                EcranAuditVizual(configuratie: configuratieAudit, profilLocal: profilLocal)
            } else {
                continutAutentificare
            }
#else
            continutAutentificare
#endif
        }
        .environment(\.culoriHabitQuest, culori)
        .dynamicTypeSize(textMaritActiv ? max(marimeText, .xxLarge) : marimeText)
        .preferredColorScheme(modAspect.schemaCulori)
        .tint(culori.actiune)
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .onChange(of: autentificare.sesiune?.user.id) { sesiuneVeche, sesiuneNoua in
            if PoliticaOnboarding.reseteazaSkipLaDelogare(
                sesiuneVeche: sesiuneVeche,
                sesiuneNoua: sesiuneNoua
            ) {
                introducereOmisaInSesiune = false
            }
        }
    }

    @ViewBuilder
    private var continutAutentificare: some View {
        Group {
            if !autentificare.esteInitializat {
                ProgressView("Se verifică sesiunea…")
            } else if autentificare.necesitaParolaNoua {
                EcranParolaNoua(autentificare: autentificare)
            } else if let profilLocal {
                EcranAcasa(
                    autentificare: autentificare,
                    esteDemo: esteDemo,
                    iesireDemo: {
                        esteDemo = false
                        introducereOmisaInSesiune = false
                    },
                    profilLocal: profilLocal,
                    initialTab: .today
                )
                .id(profilLocal.id)
            } else if PoliticaOnboarding.afiseazaIntroducerea(
                sesiuneValida: autentificare.sesiune?.user.id != nil,
                omisaInSesiune: introducereOmisaInSesiune
            ) {
                EcranBunVenit {
                    introducereOmisaInSesiune = true
                }
            } else {
                EcranAutentificare(autentificare: autentificare) {
                    esteDemo = true
                }
            }
        }
    }
}

enum PoliticaOnboarding {
    static func afiseazaIntroducerea(sesiuneValida: Bool, omisaInSesiune: Bool) -> Bool {
        !sesiuneValida && !omisaInSesiune
    }

    static func reseteazaSkipLaDelogare(sesiuneVeche: UUID?, sesiuneNoua: UUID?) -> Bool {
        sesiuneVeche != nil && sesiuneNoua == nil
    }
}

#if DEBUG
private struct EcranAuditVizual: View {
    let configuratie: ConfiguratieAuditVizuala
    let profilLocal: ProfilLocalHabitQuest

    @State private var gestionar: GestionarObiceiuri
    @State private var personaj: Personaj

    init(configuratie: ConfiguratieAuditVizuala, profilLocal: ProfilLocalHabitQuest) {
        self.configuratie = configuratie
        self.profilLocal = profilLocal

        let gestionar = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: profilLocal.fisierObiceiuri)
        )
        if gestionar.stare.obiceiuri.isEmpty && gestionar.stare.completari.isEmpty {
            do {
                try gestionar.importaCopia(InitializatorProfilDemo.stareInitiala())
                profilLocal.defaults.set(true, forKey: InitializatorProfilDemo.cheiePreferinta)
            } catch {
                print("[HabitQuest Visual Audit] Nu s-a putut initializa profilul izolat: \(error)")
            }
        }
        _gestionar = State(initialValue: gestionar)
        _personaj = State(initialValue: StocarePersonaj.incarca(din: profilLocal.defaults))
    }

    var body: some View {
        Group {
            switch configuratie.ecran {
            case .welcome:
                EcranBunVenit(deschideAutentificarea: {})
            case .login:
                EcranAutentificare(autentificare: GestionarAutentificare(client: nil), continuaDemo: {})
            case .home:
                EcranAcasa(
                    esteDemo: true,
                    profilLocal: profilLocal,
                    initialTab: configuratie.fila
                )
            case .habitCreate:
                NavigationStack {
                    EcranAdaugaObicei(gestionar: gestionar)
                }
            case .habitDetail:
                NavigationStack {
                    if let obicei = gestionar.stare.obiceiuri.first {
                        EcranDetaliiObicei(gestionar: gestionar, obiceiID: obicei.id)
                    } else {
                        StareContinut("Nu există obiceiuri de inspectat", pictograma: "checklist")
                    }
                }
            case .characterCreator:
                PanouAspectPersonaj(personaj: $personaj, animatiePermisa: true)
            }
        }
        .onAppear {
            configuratie.marcheazaRandarePregatita(in: profilLocal)
        }
    }
}
#endif

private struct ConfiguratieAuditVizuala {
    enum Ecran: String {
        case welcome
        case login
        case home
        case habitCreate = "habit-create"
        case habitDetail = "habit-detail"
        case characterCreator = "character-creator"
    }

    let profilLocal: ProfilLocalHabitQuest
    let ecran: Ecran
    let fila: FilaAcasa
    let nonceCaptura: String

    func marcheazaRandarePregatita(in profil: ProfilLocalHabitQuest) {
        let director = profil.fisierObiceiuri.deletingLastPathComponent()
        let marker = director.appendingPathComponent("audit-ready.txt")

        do {
            try FileManager.default.createDirectory(
                at: director,
                withIntermediateDirectories: true
            )
            try Data(nonceCaptura.utf8).write(to: marker, options: .atomic)
        } catch {
            print("[HabitQuest Visual Audit] Nu s-a putut confirma randarea: \(error)")
        }
    }

    static func dinArgumente() -> Self? {
#if DEBUG
        let argumente = ProcessInfo.processInfo.arguments
        guard argumente.contains("--hq-visual-audit") else { return nil }

        func valoare(_ nume: String, implicita: String) -> String {
            argumente.first(where: { $0.hasPrefix("\(nume)=") })?
                .components(separatedBy: "=").dropFirst().joined(separator: "=") ?? implicita
        }

        let id = valoare("--hq-audit-id", implicita: "sprint02")
        let nonceCaptura = valoare("--hq-audit-nonce", implicita: UUID().uuidString)
        let tema = TemaCromatica(rawValue: valoare("--hq-audit-theme", implicita: "cloud")) ?? .cloud
        let mod = ModAspect(rawValue: valoare("--hq-audit-mode", implicita: "light")) ?? .light
        let profil = ProfilLocalHabitQuest.auditDemo(id: id)
        profil.defaults.set(tema.rawValue, forKey: TemaCromatica.cheie)
        profil.defaults.set(mod.rawValue, forKey: ModAspect.cheie)
        profil.defaults.set(true, forKey: "animatiiActive")
        profil.defaults.set(true, forKey: "vibratiiActive")
        let ecran = Ecran(rawValue: valoare("--hq-audit-screen", implicita: "home")) ?? .home
        let filaBruta = valoare("--hq-audit-tab", implicita: "today")
        let fila = FilaAcasa(rawValue: filaBruta == "settings" ? "setari" : filaBruta) ?? .today
        return Self(profilLocal: profil, ecran: ecran, fila: fila, nonceCaptura: nonceCaptura)
#else
        return nil
#endif
    }
}
