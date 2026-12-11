import Foundation
import MotorObiceiuri

enum InitializatorProfilDemo {
    static let cheiePreferinta = "profilDemoObiceiuriInitializate"

    static func stareInitiala(
        dataCurenta: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> StareObiceiuri {
        GeneratorProfilDemo.genereaza(dataCurenta: dataCurenta, calendar: calendar)
    }
}
