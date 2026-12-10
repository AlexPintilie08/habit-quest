import Foundation
import MotorObiceiuri

enum InitializatorProfilDemo {
    static let cheiePreferinta = "profilDemoObiceiuriInitializate"

    private struct SablonObicei {
        let nume: String
        let obiectiv: Int
        let unitate: UnitateObiectiv
        let zileCompletate: Set<Int>
    }

    static func stareInitiala(
        dataCurenta: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> StareObiceiuri {
        let sabloane = [
            SablonObicei(
                nume: "Bea apă",
                obiectiv: 8,
                unitate: .sesiuni,
                zileCompletate: [1, 2, 4, 5]
            ),
            SablonObicei(
                nume: "Fă mișcare",
                obiectiv: 30,
                unitate: .minute,
                zileCompletate: [1, 3, 5]
            ),
            SablonObicei(
                nume: "Citește",
                obiectiv: 15,
                unitate: .minute,
                zileCompletate: [0, 1, 2, 3, 4, 6]
            ),
            SablonObicei(
                nume: "Meditează",
                obiectiv: 10,
                unitate: .minute,
                zileCompletate: [0, 1, 3, 4, 6]
            ),
            SablonObicei(
                nume: "Dormi",
                obiectiv: 1,
                unitate: .sesiuni,
                zileCompletate: [0, 1, 2, 3, 4, 5, 6]
            ),
            SablonObicei(
                nume: "Redu timpul pe telefon",
                obiectiv: 30,
                unitate: .minute,
                zileCompletate: [0, 2, 3, 4, 5]
            )
        ]
        let obiceiuri = sabloane.map { sablon in
            Obicei(
                nume: sablon.nume,
                obiectiv: sablon.obiectiv,
                unitate: sablon.unitate,
                frecventa: .zilnica,
                dataCrearii: dataCurenta
            )
        }
        let inceputulZilei = calendar.startOfDay(for: dataCurenta)
        let completari = obiceiuri.indices.flatMap { index in
            sabloane[index].zileCompletate.sorted().compactMap { zileInUrma in
                guard let data = calendar.date(byAdding: .day, value: -zileInUrma, to: inceputulZilei) else {
                    return nil
                }
                return CompletareObicei(
                    obiceiID: obiceiuri[index].id,
                    zi: ZiCalendaristica(data: data, calendar: calendar)
                )
            }
        }

        return StareObiceiuri(obiceiuri: obiceiuri, completari: completari)
    }
}
