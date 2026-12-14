import Foundation
import MotorObiceiuri

enum InitializatorProfilDemo {
    static let cheiePreferinta = "profilDemoObiceiuriInitializate"

    enum Rezultat {
        case ignorat
        case dejaInitializat
        case pastratDateExistente
        case initializat
        case indisponibil
    }

    static func stareInitiala(
        dataCurenta: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> StareObiceiuri {
        GeneratorProfilDemo.genereaza(dataCurenta: dataCurenta, calendar: calendar)
    }

    @MainActor
    @discardableResult
    static func initializeazaDacaEsteNecesara(
        profilLocal: ProfilLocalHabitQuest,
        gestionar: GestionarObiceiuri
    ) -> Rezultat {
        guard profilLocal.esteDemo else { return .ignorat }
        guard !profilLocal.defaults.bool(forKey: cheiePreferinta) else { return .dejaInitializat }
        guard gestionar.poateModificaDatele else { return .indisponibil }

        let stare = gestionar.stare
        let areDateExistente = !stare.obiceiuri.isEmpty
            || !stare.completari.isEmpty
            || !stare.pozitiiCladiri.isEmpty
            || stare.instantaneeZilnice.contains {
                $0.esteFinalizat || !$0.intrari.isEmpty || !$0.evenimenteRPG.isEmpty
            }

        guard !areDateExistente else {
            profilLocal.defaults.set(true, forKey: cheiePreferinta)
            return .pastratDateExistente
        }

        do {
            try gestionar.importaCopia(stareInitiala())
            profilLocal.defaults.set(true, forKey: cheiePreferinta)
            return .initializat
        } catch {
            return .indisponibil
        }
    }
}
