import SwiftUI

struct FluxAplicatie: View {
    @AppStorage(ModAspect.cheie) private var modAspect = ModAspect.sistem
    @AppStorage("introducereFinalizata") private var introducereFinalizata = false
    @State private var autentificare = GestionarAutentificare()
    @State private var esteDemo = false

    var body: some View {
        ContinutAplicatie(
            autentificare: autentificare,
            esteDemo: $esteDemo,
            introducereFinalizata: $introducereFinalizata
        )
            .preferredColorScheme(modAspect.schemaCulori)
            .onOpenURL { autentificare.gestioneazaLinkul($0) }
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

    let autentificare: GestionarAutentificare
    @Binding var esteDemo: Bool
    @Binding var introducereFinalizata: Bool

    var body: some View {
        let culori = CuloriHabitQuest(
            tema: tema,
            accent: accent,
            intunecat: schemaCulori == .dark,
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
                    iesireDemo: { esteDemo = false },
                    profilLocal: profilLocal
                )
                .id(profilLocal.id)
            } else if !introducereFinalizata {
                EcranBunVenit {
                    introducereFinalizata = true
                }
            } else {
                EcranAutentificare(autentificare: autentificare) {
                    esteDemo = true
                }
            }
        }
        .environment(\.culoriHabitQuest, culori)
        .dynamicTypeSize(textMaritActiv ? max(marimeText, .xxLarge) : marimeText)
        .tint(culori.actiune)
        .background(culori.fundalPrincipal.ignoresSafeArea())
    }

    private var profilLocal: ProfilLocalHabitQuest? {
        if let utilizatorID = autentificare.sesiune?.user.id {
            return .cont(utilizatorID)
        }
        return esteDemo ? .demo : nil
    }
}
