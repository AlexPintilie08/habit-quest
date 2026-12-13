import Foundation

enum CampPreferintaProfil: String, CaseIterable {
    case numeProfil = "numeProfilLocal"
    case tema = "temaCromatica"
    case modAspect = "temaAplicatie"
    case accent = "accentCromatic"
    case sunete = "efecteSonoreActive"
    case haptice = "vibratiiActive"
    case animatii = "animatiiActive"
    case mementoActiv = "mementoZilnicActiv"
    case mementoMinute = "mementoZilnicMinute"
}

enum ValoarePreferintaProfil: Equatable {
    case text(String)
    case flag(Bool)
    case numar(Int)
}

struct PreferinteProfil: Equatable {
    var numeProfil: String
    var tema: TemaCromatica
    var modAspect: ModAspect
    var accent: AccentCromatic
    var sunete: Bool
    var haptice: Bool
    var animatii: Bool
    var mementoActiv: Bool
    var mementoMinute: Int

    init(defaults: UserDefaults) {
        numeProfil = defaults.string(forKey: "numeProfilLocal") ?? ""
        tema = defaults.string(forKey: TemaCromatica.cheie).flatMap(TemaCromatica.init(rawValue:)) ?? .cloud
        modAspect = defaults.string(forKey: ModAspect.cheie).flatMap(ModAspect.init(rawValue:)) ?? .sistem
        accent = defaults.string(forKey: AccentCromatic.cheie).flatMap(AccentCromatic.init(rawValue:)) ?? .automat
        sunete = defaults.object(forKey: "efecteSonoreActive") as? Bool ?? true
        haptice = defaults.object(forKey: "vibratiiActive") as? Bool ?? true
        animatii = defaults.object(forKey: "animatiiActive") as? Bool ?? true
        mementoActiv = defaults.object(forKey: "mementoZilnicActiv") as? Bool ?? false
        let minute = defaults.object(forKey: "mementoZilnicMinute") as? Int ?? 20 * 60
        mementoMinute = min(max(minute, 0), 23 * 60 + 59)
    }

    init(nume: String, preferinte: RandPreferinteRemote?) throws {
        numeProfil = nume
        guard let tema = TemaCromatica(rawValue: preferinte?.tema ?? "cloud"),
              let modAspect = Self.modAspectDinCloud(preferinte?.modAspect ?? "system"),
              let accent = AccentCromatic(rawValue: preferinte?.accent ?? "automat")
        else { throw EroareConversieSincronizare.dateInvalide }
        self.tema = tema
        self.modAspect = modAspect
        self.accent = accent
        sunete = preferinte?.sunete ?? true
        haptice = preferinte?.haptice ?? true
        animatii = preferinte?.animatii ?? true
        mementoActiv = preferinte?.mementoActiv ?? false
        let minute = preferinte?.mementoMinute ?? 20 * 60
        guard (0...23 * 60 + 59).contains(minute) else {
            throw EroareConversieSincronizare.dateInvalide
        }
        mementoMinute = minute
    }

    func valoare(pentru camp: CampPreferintaProfil) -> ValoarePreferintaProfil {
        switch camp {
        case .numeProfil: .text(numeProfil)
        case .tema: .text(tema.rawValue)
        case .modAspect: .text(modAspect.rawValue)
        case .accent: .text(accent.rawValue)
        case .sunete: .flag(sunete)
        case .haptice: .flag(haptice)
        case .animatii: .flag(animatii)
        case .mementoActiv: .flag(mementoActiv)
        case .mementoMinute: .numar(mementoMinute)
        }
    }

    mutating func copiaza(_ camp: CampPreferintaProfil, din sursa: PreferinteProfil) {
        switch camp {
        case .numeProfil: numeProfil = sursa.numeProfil
        case .tema: tema = sursa.tema
        case .modAspect: modAspect = sursa.modAspect
        case .accent: accent = sursa.accent
        case .sunete: sunete = sursa.sunete
        case .haptice: haptice = sursa.haptice
        case .animatii: animatii = sursa.animatii
        case .mementoActiv: mementoActiv = sursa.mementoActiv
        case .mementoMinute: mementoMinute = sursa.mementoMinute
        }
    }

    func salveaza(in defaults: UserDefaults) {
        defaults.set(numeProfil, forKey: CampPreferintaProfil.numeProfil.rawValue)
        defaults.set(tema.rawValue, forKey: CampPreferintaProfil.tema.rawValue)
        defaults.set(modAspect.rawValue, forKey: CampPreferintaProfil.modAspect.rawValue)
        defaults.set(accent.rawValue, forKey: CampPreferintaProfil.accent.rawValue)
        defaults.set(sunete, forKey: CampPreferintaProfil.sunete.rawValue)
        defaults.set(haptice, forKey: CampPreferintaProfil.haptice.rawValue)
        defaults.set(animatii, forKey: CampPreferintaProfil.animatii.rawValue)
        defaults.set(mementoActiv, forKey: CampPreferintaProfil.mementoActiv.rawValue)
        defaults.set(mementoMinute, forKey: CampPreferintaProfil.mementoMinute.rawValue)
    }

    func patch(pentru campuri: Set<CampPreferintaProfil>) -> PreferinteSyncPatch {
        PreferinteSyncPatch(
            tema: campuri.contains(.tema) ? tema.rawValue : nil,
            modAspect: campuri.contains(.modAspect) ? Self.modAspectPentruCloud(modAspect) : nil,
            accent: campuri.contains(.accent) ? accent.rawValue : nil,
            sunete: campuri.contains(.sunete) ? sunete : nil,
            haptice: campuri.contains(.haptice) ? haptice : nil,
            animatii: campuri.contains(.animatii) ? animatii : nil,
            mementoActiv: campuri.contains(.mementoActiv) ? mementoActiv : nil,
            mementoMinute: campuri.contains(.mementoMinute) ? mementoMinute : nil
        )
    }

    private static func modAspectDinCloud(_ valoare: String) -> ModAspect? {
        switch valoare {
        case "system": .sistem
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private static func modAspectPentruCloud(_ valoare: ModAspect) -> String {
        switch valoare {
        case .sistem: "system"
        case .light: "light"
        case .dark: "dark"
        }
    }
}
