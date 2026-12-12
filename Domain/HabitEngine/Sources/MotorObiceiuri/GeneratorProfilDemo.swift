import Foundation

public enum GeneratorProfilDemo {
    public static let numarZileIstoric = 180

    private struct Sablon {
        let identificator: String
        let nume: String
        let tip: TipObicei
        let obiectiv: Int
        let unitate: UnitateObiectiv
        let frecventa: FrecventaObicei
        let dificultate: DificultateObicei
        let categorie: CategorieObicei
        let vechimeZile: Int
        let completariIstorice: Int
        let abateriIstorice: Int
        let succesRecent: ClosedRange<Int>?

        var id: UUID { UUID(uuidString: identificator)! }
    }

    private static let sabloane: [Sablon] = [
        Sablon(identificator: "D0000000-0000-4000-8000-000000000001", nume: "Citește", tip: .pozitiv, obiectiv: 20, unitate: .minute, frecventa: .zilnica, dificultate: .mediu, categorie: .invatare, vechimeZile: 179, completariIstorice: 149, abateriIstorice: 0, succesRecent: 1...14),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000002", nume: "Fă mișcare", tip: .pozitiv, obiectiv: 30, unitate: .minute, frecventa: .zilnica, dificultate: .mediu, categorie: .activitateFizica, vechimeZile: 160, completariIstorice: 35, abateriIstorice: 0, succesRecent: 5...7),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000003", nume: "Bea apă", tip: .pozitiv, obiectiv: 8, unitate: .sesiuni, frecventa: .zilnica, dificultate: .usor, categorie: .sanatate, vechimeZile: 177, completariIstorice: 65, abateriIstorice: 0, succesRecent: 1...3),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000004", nume: "Meditează", tip: .pozitiv, obiectiv: 10, unitate: .minute, frecventa: .zilnica, dificultate: .usor, categorie: .sanatate, vechimeZile: 140, completariIstorice: 66, abateriIstorice: 0, succesRecent: 1...3),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000005", nume: "Învață programare", tip: .pozitiv, obiectiv: 45, unitate: .minute, frecventa: .saptamanala(sesiuniTinta: 3), dificultate: .dificil, categorie: .invatare, vechimeZile: 130, completariIstorice: 0, abateriIstorice: 0, succesRecent: nil),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000006", nume: "Studiază pentru facultate", tip: .pozitiv, obiectiv: 60, unitate: .minute, frecventa: .saptamanala(sesiuniTinta: 3), dificultate: .dificil, categorie: .invatare, vechimeZile: 120, completariIstorice: 0, abateriIstorice: 0, succesRecent: nil),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000007", nume: "Fă o plimbare", tip: .pozitiv, obiectiv: 20, unitate: .minute, frecventa: .saptamanala(sesiuniTinta: 2), dificultate: .usor, categorie: .activitateFizica, vechimeZile: 110, completariIstorice: 0, abateriIstorice: 0, succesRecent: nil),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000008", nume: "Menține un program regulat de somn", tip: .pozitiv, obiectiv: 1, unitate: .sesiuni, frecventa: .saptamanala(sesiuniTinta: 5), dificultate: .mediu, categorie: .sanatate, vechimeZile: 100, completariIstorice: 0, abateriIstorice: 0, succesRecent: nil),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000009", nume: "Scrie în jurnal", tip: .pozitiv, obiectiv: 10, unitate: .minute, frecventa: .zilnica, dificultate: .mediu, categorie: .disciplina, vechimeZile: 90, completariIstorice: 30, abateriIstorice: 0, succesRecent: 1...3),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000010", nume: "Lucrează la un proiect creativ", tip: .pozitiv, obiectiv: 1, unitate: .sesiuni, frecventa: .saptamanala(sesiuniTinta: 2), dificultate: .mediu, categorie: .creativitate, vechimeZile: 70, completariIstorice: 0, abateriIstorice: 0, succesRecent: nil),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000011", nume: "Organizează spațiul de lucru", tip: .pozitiv, obiectiv: 1, unitate: .sesiuni, frecventa: .zilnica, dificultate: .usor, categorie: .disciplina, vechimeZile: 20, completariIstorice: 10, abateriIstorice: 0, succesRecent: 1...2),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000012", nume: "Evită fumatul", tip: .negativ, obiectiv: 1, unitate: .sesiuni, frecventa: .zilnica, dificultate: .dificil, categorie: .sanatate, vechimeZile: 175, completariIstorice: 147, abateriIstorice: 0, succesRecent: 1...14),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000013", nume: "Redu consumul excesiv de dulciuri", tip: .negativ, obiectiv: 1, unitate: .sesiuni, frecventa: .zilnica, dificultate: .mediu, categorie: .sanatate, vechimeZile: 150, completariIstorice: 42, abateriIstorice: 5, succesRecent: 1...3),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000014", nume: "Evită doomscrolling-ul", tip: .negativ, obiectiv: 1, unitate: .sesiuni, frecventa: .zilnica, dificultate: .mediu, categorie: .disciplina, vechimeZile: 135, completariIstorice: 12, abateriIstorice: 2, succesRecent: nil),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000015", nume: "Evită procrastinarea", tip: .negativ, obiectiv: 1, unitate: .sesiuni, frecventa: .zilnica, dificultate: .dificil, categorie: .disciplina, vechimeZile: 115, completariIstorice: 30, abateriIstorice: 9, succesRecent: nil),
        Sablon(identificator: "D0000000-0000-4000-8000-000000000016", nume: "Evită consumul inutil de energizante", tip: .negativ, obiectiv: 1, unitate: .sesiuni, frecventa: .zilnica, dificultate: .mediu, categorie: .sanatate, vechimeZile: 80, completariIstorice: 65, abateriIstorice: 8, succesRecent: nil)
    ]

    public static func genereaza(
        dataCurenta: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> StareObiceiuri {
        let azi = calendar.startOfDay(for: dataCurenta)
        let obiceiuri = sabloane.map { sablon in
            Obicei(
                id: sablon.id,
                nume: sablon.nume,
                tip: sablon.tip,
                dificultate: sablon.dificultate,
                categorie: sablon.categorie,
                obiectiv: sablon.obiectiv,
                unitate: sablon.unitate,
                frecventa: sablon.frecventa,
                dataCrearii: calendar.date(byAdding: .day, value: -sablon.vechimeZile, to: azi) ?? azi
            )
        }
        var completari: [CompletareObicei] = []
        var rezultate: [String: RezultatObiceiZi] = [:]

        for (index, sablon) in sabloane.enumerated() {
            let id = obiceiuri[index].id
            if sablon.tip == .pozitiv {
                if case .zilnica = sablon.frecventa {
                    let zileSelectate = selecteazaZile(
                        index: index,
                        vechime: sablon.vechimeZile,
                        numar: sablon.completariIstorice,
                        rezervate: sablon.succesRecent,
                        excluzand: index == 1 ? Set(1...4) : []
                    )
                    for offset in zileSelectate {
                        guard let data = calendar.date(byAdding: .day, value: -offset, to: azi) else { continue }
                        let zi = ZiCalendaristica(data: data, calendar: calendar)
                        completari.append(CompletareObicei(obiceiID: id, zi: zi))
                        rezultate[cheieRezultat(id, offset)] = .completat
                    }
                } else {
                    for offset in zileSaptamanaleSelectate(sablon, index: index, azi: azi, calendar: calendar) {
                        guard let data = calendar.date(byAdding: .day, value: -offset, to: azi) else { continue }
                        let zi = ZiCalendaristica(data: data, calendar: calendar)
                        completari.append(CompletareObicei(obiceiID: id, zi: zi))
                        rezultate[cheieRezultat(id, offset)] = .completat
                    }
                }
            } else {
                let evitari = selecteazaZile(index: index, vechime: sablon.vechimeZile, numar: sablon.completariIstorice, rezervate: sablon.succesRecent)
                let abateri = selecteazaZile(index: index + 29, vechime: sablon.vechimeZile, numar: sablon.abateriIstorice, rezervate: nil, excluzand: evitari)
                for offset in evitari { rezultate[cheieRezultat(id, offset)] = .evitat }
                for offset in abateri { rezultate[cheieRezultat(id, offset)] = .abatere }
            }
        }

        completari.sort { $0.id < $1.id }
        let intrariPeZi = construiesteIntrariSaptamanale(
            sabloane: sabloane,
            obiceiuri: obiceiuri,
            completari: completari,
            azi: azi,
            calendar: calendar
        )
        var instantanee = (0..<numarZileIstoric).compactMap { offset -> InstantaneuZi? in
            guard let data = calendar.date(byAdding: .day, value: -offset, to: azi) else { return nil }
            let zi = ZiCalendaristica(data: data, calendar: calendar)
            var intrari: [IntrareInstantaneuZi] = []
            var evenimente: [EvenimentRPGInstantaneu] = []

            for (index, sablon) in sabloane.enumerated() where offset <= sablon.vechimeZile {
                let obicei = obiceiuri[index]
                let rezultat: RezultatObiceiZi
                if offset == 0 {
                    rezultat = .inAsteptare
                } else if let rezultatSeed = rezultate[cheieRezultat(obicei.id, offset)] {
                    rezultat = rezultatSeed
                } else if sablon.tip == .pozitiv, case .zilnica = sablon.frecventa,
                          offset < 14 || (offset + index * 3).isMultiple(of: 4) {
                    rezultat = .ratat
                } else {
                    rezultat = .necunoscut
                }

                let rezultatSaptamanal = intrariPeZi[cheieRezultat(obicei.id, offset)]
                intrari.append(IntrareInstantaneuZi(
                    obiceiID: obicei.id,
                    nume: obicei.nume,
                    tip: obicei.tip,
                    obiectiv: obicei.obiectiv,
                    unitate: obicei.unitate,
                    frecventa: obicei.frecventa,
                    categorie: obicei.categorie,
                    rezultat: rezultat,
                    rezultatSaptamanal: rezultatSaptamanal
                ))

                if obicei.tip == .negativ, rezultat == .evitat || rezultat == .abatere {
                    evenimente.append(EvenimentRPGInstantaneu(
                        id: "boss-\(obicei.id.uuidString)-\(zi.id)",
                        obiceiID: obicei.id,
                        tip: rezultat == .evitat ? .lovituraBoss : .regenerareBoss,
                        valoare: rezultat == .evitat ? 10 : 5
                    ))
                }
            }
            return InstantaneuZi(zi: zi, intrari: intrari, evenimenteRPG: evenimente, esteFinalizat: offset != 0)
        }
        instantanee.sort { ($0.zi.data(in: calendar) ?? .distantPast) < ($1.zi.data(in: calendar) ?? .distantPast) }

        let pozitii = obiceiuri.enumerated().compactMap { index, obicei -> PozitieCladireObicei? in
            guard obicei.tip == .pozitiv else { return nil }
            let unghi = Double(index) * 2.399963229728653
            let raza = 0.12 + Double(index % 4) * 0.075
            return PozitieCladireObicei(
                obiceiID: obicei.id,
                x: min(0.95, max(0.05, 0.5 + cos(unghi) * raza)),
                y: min(0.95, max(0.05, 0.5 + sin(unghi) * raza)),
                tipCladire: .recomandat(pentru: obicei.categorie)
            )
        }

        return StareObiceiuri(obiceiuri: obiceiuri, completari: completari, instantaneeZilnice: instantanee, pozitiiCladiri: pozitii)
    }

    private static func construiesteIntrariSaptamanale(
        sabloane: [Sablon], obiceiuri: [Obicei], completari: [CompletareObicei], azi: Date, calendar: Calendar
    ) -> [String: RezultatObiceiZi] {
        var rezultate: [String: RezultatObiceiZi] = [:]
        for (index, sablon) in sabloane.enumerated() {
            guard case let .saptamanala(tinta) = sablon.frecventa else { continue }
            let zileEligibile = (1...sablon.vechimeZile).compactMap { offset -> (Int, Date, Date)? in
                guard let data = calendar.date(byAdding: .day, value: -offset, to: azi),
                      let interval = calendar.dateInterval(of: .weekOfYear, for: data) else { return nil }
                return (offset, data, interval.start)
            }
            let grupuri = Dictionary(grouping: zileEligibile, by: { $0.2 })
            for (inceputSaptamana, zile) in grupuri {
                guard inceputSaptamana < (calendar.dateInterval(of: .weekOfYear, for: azi)?.start ?? azi),
                      let ultimaZi = zile.max(by: { $0.1 < $1.1 }) else { continue }
                let completariSaptamana = completari.filter { completare in
                    guard completare.obiceiID == obiceiuri[index].id,
                          let data = completare.zi.data(in: calendar) else { return false }
                    return calendar.dateInterval(of: .weekOfYear, for: data)?.start == inceputSaptamana
                }.count
                rezultate[cheieRezultat(obiceiuri[index].id, ultimaZi.0)] = completariSaptamana >= tinta ? .completat : .ratat
            }
        }
        return rezultate
    }

    private static func zileSaptamanaleSelectate(_ sablon: Sablon, index: Int, azi: Date, calendar: Calendar) -> Set<Int> {
        guard case let .saptamanala(tinta) = sablon.frecventa else { return [] }
        let eligibile = (1...sablon.vechimeZile).compactMap { offset -> (Int, Date, Date)? in
            guard let data = calendar.date(byAdding: .day, value: -offset, to: azi),
                  let interval = calendar.dateInterval(of: .weekOfYear, for: data) else { return nil }
            return (offset, data, interval.start)
        }
        let grupuri = Dictionary(grouping: eligibile, by: { $0.2 })
        return Set(grupuri.sorted(by: { $0.key < $1.key }).enumerated().flatMap { element in
            let (ordinalSaptamana, pereche) = element
            let zile = pereche.value
            let tintaAtinge = (ordinalSaptamana + index * 3).isMultiple(of: 5) == false
            let numar = min(zile.count, tintaAtinge ? tinta : max(0, tinta - 1))
            return zile.sorted {
                scor($0.0, index: index) == scor($1.0, index: index) ? $0.0 < $1.0 : scor($0.0, index: index) < scor($1.0, index: index)
            }.prefix(numar).map { $0.0 }
        })
    }

    private static func selecteazaZile(
        index: Int,
        vechime: Int,
        numar: Int,
        rezervate: ClosedRange<Int>?,
        excluzand excluse: Set<Int> = []
    ) -> Set<Int> {
        guard vechime > 0, numar > 0 else { return [] }
        let eligibile = Set(1...vechime).subtracting(excluse)
        let fixate = Set((rezervate.map(Array.init) ?? []).filter { eligibile.contains($0) })
        let ramase = eligibile.subtracting(fixate).sorted {
            scor($0, index: index) == scor($1, index: index) ? $0 < $1 : scor($0, index: index) < scor($1, index: index)
        }
        return fixate.union(ramase.prefix(max(0, numar - fixate.count)))
    }

    private static func scor(_ zi: Int, index: Int) -> Int {
        (zi * 1_103_515_245 &+ (index + 7) * 12_345 &+ 0x5EED) % 2_147_483_647
    }

    private static func cheieRezultat(_ id: UUID, _ offset: Int) -> String {
        "\(id.uuidString):\(offset)"
    }
}
