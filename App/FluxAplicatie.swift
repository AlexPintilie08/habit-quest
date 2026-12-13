import SwiftUI

struct FluxAplicatie: View {
    @State private var autentificare = GestionarAutentificare()
    @State private var esteDemo = false
    @State private var introducereOmisaInSesiune = false

    var body: some View {
        let profilLocal = profilLocal
        let defaults = profilLocal?.defaults ?? .standard

        ContinutAplicatie(
            autentificare: autentificare,
            esteDemo: $esteDemo,
            introducereOmisaInSesiune: $introducereOmisaInSesiune,
            profilLocal: profilLocal,
            defaults: defaults
        )
            .id(profilLocal?.id ?? "sesiune")
            .defaultAppStorage(defaults)
            .onOpenURL { autentificare.gestioneazaLinkul($0) }
    }

    private var profilLocal: ProfilLocalHabitQuest? {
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

    init(
        autentificare: GestionarAutentificare,
        esteDemo: Binding<Bool>,
        introducereOmisaInSesiune: Binding<Bool>,
        profilLocal: ProfilLocalHabitQuest?,
        defaults: UserDefaults
    ) {
        self.autentificare = autentificare
        _esteDemo = esteDemo
        _introducereOmisaInSesiune = introducereOmisaInSesiune
        self.profilLocal = profilLocal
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
            if !autentificare.esteInitializat {
                ProgressView("Se verifică sesiunea…")
                    .tint(culori.actiune)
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
                    profilLocal: profilLocal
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
}

enum PoliticaOnboarding {
    static func afiseazaIntroducerea(sesiuneValida: Bool, omisaInSesiune: Bool) -> Bool {
        !sesiuneValida && !omisaInSesiune
    }

    static func reseteazaSkipLaDelogare(sesiuneVeche: UUID?, sesiuneNoua: UUID?) -> Bool {
        sesiuneVeche != nil && sesiuneNoua == nil
    }
}
