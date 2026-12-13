import SwiftUI
import UIKit

enum ModAspect: String, CaseIterable {
    case sistem
    case light
    case dark

    static let cheie = "temaAplicatie"

    var titlu: String {
        switch self {
        case .sistem: "Sistem"
        case .light: "Luminos"
        case .dark: "Întunecat"
        }
    }

    var schemaCulori: ColorScheme? {
        switch self {
        case .sistem: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum TemaCromatica: String, CaseIterable {
    case cloud
    case midnight
    case forest
    case parchment
    case obsidian
    case arcane

    static let cheie = "temaCromatica"

    var titlu: String { rawValue.capitalized }

    fileprivate func suprafete(intunecat: Bool) -> (fundal: UInt32, strat: UInt32, alternativ: UInt32) {
        switch self {
        case .cloud:
            intunecat ? (0x1B1E20, 0x24282B, 0x2D3336) : (0xF9FAF8, 0xFFFFFF, 0xF1F3F4)
        case .midnight:
            intunecat ? (0x17191B, 0x202428, 0x2A3036) : (0xF2F5F8, 0xFBFCFE, 0xE8EDF2)
        case .forest:
            intunecat ? (0x17211C, 0x202C25, 0x29372E) : (0xF1F6EF, 0xFAFCF8, 0xE7EFE5)
        case .parchment:
            intunecat ? (0x231D18, 0x2D251E, 0x382F26) : (0xF8F1E5, 0xFFFAF1, 0xF1E7D7)
        case .obsidian:
            intunecat ? (0x101112, 0x191B1D, 0x222528) : (0xF3F3F4, 0xFCFCFC, 0xE9EAEB)
        case .arcane:
            intunecat ? (0x1D1926, 0x292333, 0x342C40) : (0xF5F1F8, 0xFDFBFE, 0xEEE7F3)
        }
    }

    fileprivate var accentImplicit: AccentCromatic {
        switch self {
        case .cloud, .midnight: .albastru
        case .forest: .petrol
        case .parchment: .aramu
        case .obsidian: .ardezie
        case .arcane: .violet
        }
    }
}

enum AccentCromatic: String, CaseIterable {
    case automat
    case albastru
    case petrol
    case aramu
    case ardezie
    case violet

    static let cheie = "accentCromatic"

    var titlu: String {
        switch self {
        case .automat: "Din temă"
        case .albastru: "Albastru"
        case .petrol: "Verde petrol"
        case .aramu: "Arămiu"
        case .ardezie: "Ardezie"
        case .violet: "Violet"
        }
    }

    fileprivate func valoare(intunecat: Bool, contrastCrescut: Bool) -> UInt32 {
        switch self {
        case .automat, .albastru:
            contrastCrescut ? (intunecat ? 0xB9DEF3 : 0x124867) : (intunecat ? 0x88ADC1 : 0x155F82)
        case .petrol:
            contrastCrescut ? (intunecat ? 0xA7E4DA : 0x104D48) : (intunecat ? 0x88C0B5 : 0x205D57)
        case .aramu:
            contrastCrescut ? (intunecat ? 0xFFD4BA : 0x61341F) : (intunecat ? 0xE0A583 : 0x884A2E)
        case .ardezie:
            contrastCrescut ? (intunecat ? 0xDBE0ED : 0x353C50) : (intunecat ? 0xACB9D2 : 0x4C556D)
        case .violet:
            contrastCrescut ? (intunecat ? 0xE4D2FF : 0x4F326D) : (intunecat ? 0xBEA7DB : 0x694883)
        }
    }
}

struct CuloriHabitQuest: Equatable {
    let tema: TemaCromatica
    let accent: AccentCromatic
    let intunecat: Bool
    let contrastCrescut: Bool

    private var suprafete: (fundal: UInt32, strat: UInt32, alternativ: UInt32) {
        tema.suprafete(intunecat: intunecat)
    }

    var fundalPrincipal: Color { culoare(suprafete.fundal) }
    var suprafataSecundara: Color { culoare(suprafete.strat) }
    var suprafataAlternativa: Color { culoare(suprafete.alternativ) }

    var actiune: Color {
        let efectiv = accent == .automat ? tema.accentImplicit : accent
        return culoare(efectiv.valoare(intunecat: intunecat, contrastCrescut: contrastCrescut))
    }

    var textPrincipal: Color { adaptiv(0x1F262C, 0xF2F4F5, 0x101618, 0xFFFFFF) }
    var textSecundar: Color { adaptiv(0x5B646D, 0xB4BAC1, 0x3B444B, 0xDCE2E7) }
    var textPeAccent: Color { culoare(intunecat ? 0x17191B : 0xFFFFFF) }
    var accentChihlimbar: Color { adaptiv(0x80530D, 0xD0B17A, 0x674205, 0xF9DDA8) }
    var progres: Color { adaptiv(0x286B4B, 0x8EB59B, 0x1B5237, 0xB9E4C5) }
    var avertisment: Color { adaptiv(0x8A4F08, 0xD4AF73, 0x653805, 0xFFE0A6) }
    var eroare: Color { adaptiv(0x9E3637, 0xE9A0A1, 0x761D28, 0xFFCAD0) }

    var succes: Color { progres }
    var informatie: Color { actiune }
    var separator: Color { textSecundar.opacity(contrastCrescut ? 0.52 : 0.24) }
    var accentSubtil: Color { actiune.opacity(intunecat ? 0.18 : 0.10) }
    var suprafataSelectata: Color { suprafataAlternativa }
    var umbraControlPlutitor: Color { Color.black.opacity(intunecat ? 0.24 : 0.10) }

    func culoarePentru(_ familie: FamilieCuloareObicei) -> Color {
        let valori: (light: UInt32, dark: UInt32, lightHigh: UInt32, darkHigh: UInt32)
        switch familie {
        case .hidratare: valori = (0x246C99, 0x8CC8E8, 0x164F75, 0xB9E8FA)
        case .miscare: valori = (0xA45037, 0xE5A28D, 0x713421, 0xFFD0C0)
        case .citit: valori = (0x39734B, 0xA0C9A7, 0x245436, 0xCAE8CD)
        case .meditatie: valori = (0x71579A, 0xC2A8EA, 0x503B78, 0xE1D2F8)
        case .somn: valori = (0x59679A, 0xA9B6E4, 0x3D4B7C, 0xD3DBFF)
        case .telefon: valori = (0x35736B, 0x8BC7BC, 0x24564F, 0xB8E8DF)
        case .generala: valori = (0x53616A, 0xB4BAC1, 0x37434B, 0xDCE2E7)
        }
        return adaptiv(valori.light, valori.dark, valori.lightHigh, valori.darkHigh)
    }

    private func adaptiv(_ light: UInt32, _ dark: UInt32, _ lightCrescut: UInt32, _ darkCrescut: UInt32) -> Color {
        if contrastCrescut {
            return culoare(intunecat ? darkCrescut : lightCrescut)
        }
        return culoare(intunecat ? dark : light)
    }

    private func culoare(_ cod: UInt32) -> Color {
        Color(
            .sRGB,
            red: Double((cod >> 16) & 255) / 255,
            green: Double((cod >> 8) & 255) / 255,
            blue: Double(cod & 255) / 255
        )
    }
}

extension EnvironmentValues {
    @Entry var culoriHabitQuest = CuloriHabitQuest(
        tema: .cloud, accent: .automat, intunecat: false, contrastCrescut: false
    )
}

private struct FundalListaHabitQuest: ViewModifier {
    @Environment(\.culoriHabitQuest) private var culori

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(culori.fundalPrincipal)
    }
}

extension View {
    func fundalListaHabitQuest() -> some View {
        modifier(FundalListaHabitQuest())
    }
}

enum TipografieHabitQuest {
    static let afisaj = Font.largeTitle.weight(.bold)
    static let titluMare = Font.largeTitle.bold()
    static let titlu = Font.title2.bold()
    static let subtitlu = Font.title3
    static let accent = Font.headline
    static let corp = Font.body
    static let secundar = Font.subheadline
    static let detaliu = Font.caption
    static let nota = Font.footnote
}

enum SpatiiHabitQuest {
    static let nimic: CGFloat = 0
    static let mic: CGFloat = 4
    static let compact: CGFloat = 8
    static let normal: CGFloat = 12
    static let sectiune: CGFloat = 16
    static let larg: CGFloat = 20
    static let margineEcran: CGFloat = 24
    static let zonaInteractivaMinima: CGFloat = 44
}

enum RazeHabitQuest {
    static let control: CGFloat = 10
    static let suprafata: CGFloat = 16
    static let grup: CGFloat = 20
    static let capsula: CGFloat = 999
}

enum ElevatieHabitQuest {
    static let razaUmbraControlPlutitor: CGFloat = 4
    static let deplasareYControlPlutitor: CGFloat = 2
}

enum FamilieCuloareObicei {
    case hidratare
    case miscare
    case citit
    case meditatie
    case somn
    case telefon
    case generala
}

enum MiscareHabitQuest {
    static let scurta = Animation.easeInOut(duration: 0.22)
    static let selectie = Animation.easeInOut(duration: 0.16)
    static let feedback = Animation.spring(response: 0.28, dampingFraction: 0.86)

    static func permisa(_ animatiiActive: Bool, reduceMotion: Bool) -> Animation? {
        animatiiActive && !reduceMotion ? scurta : nil
    }
}

enum FeedbackHabitQuest {
    case selectie
    case succes
    case eroare

    @MainActor static func reda(_ tip: Self, activ: Bool) {
        guard activ else { return }
        switch tip {
        case .selectie:
            UISelectionFeedbackGenerator().selectionChanged()
        case .succes:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .eroare:
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}
