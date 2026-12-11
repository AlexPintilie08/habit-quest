import Foundation
import MotorObiceiuri

enum InitializatorProfilDemo {
    static let cheiePreferinta = "profilDemoObiceiuriInitializate"

    private struct SablonObicei {
        let nume: String
        let obiectiv: Int
        let unitate: UnitateObiectiv
        let dificultate: DificultateObicei
        let categorie: CategorieObicei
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
                dificultate: .usor,
                categorie: .sanatate,
                zileCompletate: Set((0..<30).filter { $0 % 7 != 6 })
            ),
            SablonObicei(
                nume: "Fă mișcare",
                obiectiv: 30,
                unitate: .minute,
                dificultate: .mediu,
                categorie: .activitateFizica,
                zileCompletate: Set((0..<30).filter { $0.isMultiple(of: 2) })
            ),
            SablonObicei(
                nume: "Citește",
                obiectiv: 15,
                unitate: .minute,
                dificultate: .mediu,
                categorie: .invatare,
                zileCompletate: Set((0..<30).filter { $0 % 7 != 2 })
            ),
            SablonObicei(
                nume: "Meditează",
                obiectiv: 10,
                unitate: .minute,
                dificultate: .usor,
                categorie: .sanatate,
                zileCompletate: Set((0..<30).filter { $0 % 4 != 2 })
            ),
            SablonObicei(
                nume: "Dormi",
                obiectiv: 1,
                unitate: .sesiuni,
                dificultate: .usor,
                categorie: .sanatate,
                zileCompletate: Set((1..<30).filter { $0 % 7 != 0 })
            ),
            SablonObicei(
                nume: "Redu timpul pe telefon",
                obiectiv: 30,
                unitate: .minute,
                dificultate: .dificil,
                categorie: .disciplina,
                zileCompletate: Set((0..<30).filter { $0 % 3 != 0 && $0 != 1 })
            )
        ]
        let inceputulZilei = calendar.startOfDay(for: dataCurenta)
        let dataCrearii = calendar.date(byAdding: .day, value: -29, to: inceputulZilei) ?? inceputulZilei
        let obiceiuri = sabloane.map { sablon in
            Obicei(
                nume: sablon.nume,
                dificultate: sablon.dificultate,
                categorie: sablon.categorie,
                obiectiv: sablon.obiectiv,
                unitate: sablon.unitate,
                frecventa: .zilnica,
                dataCrearii: dataCrearii
            )
        }
        let completari = obiceiuri.indices.flatMap { index in
            sabloane[index].zileCompletate.sorted().compactMap { zileInUrma -> CompletareObicei? in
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
