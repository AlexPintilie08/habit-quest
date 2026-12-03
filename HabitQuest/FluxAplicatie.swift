import SwiftUI

private enum EtapaAplicatie {
    case bunVenit
    case autentificareDemo
    case acasa
}

struct FluxAplicatie: View {
    @AppStorage(ModAspect.cheie) private var modAspect = ModAspect.sistem

    var body: some View {
        ContinutAplicatie()
            .preferredColorScheme(modAspect.schemaCulori)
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
    @State private var etapa = EtapaAplicatie.bunVenit

    var body: some View {
        let culori = CuloriHabitQuest(
            tema: tema,
            accent: accent,
            intunecat: schemaCulori == .dark,
            contrastCrescut: contrastCrescutActiv || contrast == .increased
        )

        Group {
            switch etapa {
            case .bunVenit:
                EcranBunVenit {
                    etapa = .autentificareDemo
                }
            case .autentificareDemo:
                EcranAutentificareDemo {
                    etapa = .acasa
                }
            case .acasa:
                EcranAcasa()
            }
        }
        .environment(\.culoriHabitQuest, culori)
        .dynamicTypeSize(textMaritActiv ? max(marimeText, .xxLarge) : marimeText)
        .tint(culori.actiune)
        .background(culori.fundalPrincipal.ignoresSafeArea())
    }
}
