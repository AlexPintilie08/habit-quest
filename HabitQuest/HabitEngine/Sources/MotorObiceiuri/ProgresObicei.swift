import Foundation

public struct ProgresObicei: Equatable, Sendable {
    public let progresCurent: Int
    public let pragSuperiorAtins: Int
    public let pragUrmator: Int?
    public let serieCurenta: Int
    public let consecventaInregistrata: Double
    public let nivelAtins: Int
    public let nivelCladire: Int
    public let nivelIntretinere: Int
    public let abateriConsecutive: Int
}

public struct StareBossObicei: Equatable, Sendable {
    public let puncteViata: Int
    public let puncteViataMaxime: Int
    public let pragAtins: Int
}

public enum MotorProgresObicei {
    public static let praguri = [3, 7, 14, 30, 66, 150]
    private static let viataBossLaPrag = [100, 95, 85, 70, 45, 15, 0]

    public static func calculeaza(
        pentru obicei: Obicei,
        in stare: StareObiceiuri,
        la data: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> ProgresObicei {
        let azi = calendar.startOfDay(for: data)
        let perioadeReusite = perioadeCuTinta(
            pentru: obicei,
            in: stare,
            panaLa: azi,
            calendar: calendar
        )
        let progres = perioadeReusite.count
        let praguriAtinse = praguri.filter { $0 <= progres }
        let pragSuperior = praguriAtinse.last ?? 0
        let pragUrmator = praguri.first { $0 > progres }
        let abateri = obicei.tip == .pozitiv
            ? abateriConsecutive(pentru: obicei, in: stare, azi: azi, calendar: calendar)
            : 0
        let nivelAtins = praguriAtinse.count
        let degradare = min(nivelAtins, abateri / 2)
        let nivelCladire = obicei.tip == .pozitiv ? nivelAtins - degradare : 0
        let nivelIntretinere = obicei.tip == .pozitiv ? max(0, 3 - min(3, abateri / 2)) : 3
        let serie = serieCurenta(
            perioade: perioadeReusite,
            obicei: obicei,
            azi: azi,
            calendar: calendar
        )

        return ProgresObicei(
            progresCurent: progres,
            pragSuperiorAtins: pragSuperior,
            pragUrmator: pragUrmator,
            serieCurenta: serie,
            consecventaInregistrata: consecventa(pentru: obicei, in: stare, panaLa: azi, calendar: calendar),
            nivelAtins: nivelAtins,
            nivelCladire: nivelCladire,
            nivelIntretinere: nivelIntretinere,
            abateriConsecutive: abateri
        )
    }

    public static func boss(
        pentru obicei: Obicei,
        in stare: StareObiceiuri,
        la data: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> StareBossObicei {
        let progres = calculeaza(pentru: obicei, in: stare, la: data, calendar: calendar)
        var penalizareRecuperabila = 0
        let evenimente = stare.instantaneeZilnice
            .sorted { prima, aDoua in
                (prima.zi.data(in: calendar) ?? .distantPast) < (aDoua.zi.data(in: calendar) ?? .distantPast)
            }
            .flatMap(\.evenimenteRPG)
            .filter { $0.obiceiID == obicei.id }
        for eveniment in evenimente {
            switch eveniment.tip {
            case .lovituraBoss:
                penalizareRecuperabila = max(0, penalizareRecuperabila - 1)
            case .regenerareBoss:
                penalizareRecuperabila += eveniment.valoare
            case .pragAtins:
                break
            }
        }
        let maxim = 100
        let baza = viataBoss(pentru: progres.progresCurent)
        return StareBossObicei(
            puncteViata: min(maxim, baza + penalizareRecuperabila),
            puncteViataMaxime: maxim,
            pragAtins: progres.pragSuperiorAtins
        )
    }

    private static func viataBoss(pentru progres: Int) -> Int {
        var pragAnterior = 0
        var viataAnterioara = viataBossLaPrag[0]
        for (index, prag) in praguri.enumerated() {
            let viataLaPrag = viataBossLaPrag[index + 1]
            if progres <= prag {
                let fractie = Double(max(0, progres - pragAnterior)) / Double(prag - pragAnterior)
                return Int((Double(viataAnterioara) + Double(viataLaPrag - viataAnterioara) * fractie).rounded())
            }
            pragAnterior = prag
            viataAnterioara = viataLaPrag
        }
        return viataBossLaPrag.last ?? 0
    }

    private static func perioadeCuTinta(
        pentru obicei: Obicei,
        in stare: StareObiceiuri,
        panaLa azi: Date,
        calendar: Calendar
    ) -> [Date] {
        let zile = zileReusite(pentru: obicei, in: stare, panaLa: azi, calendar: calendar)
        guard case let .saptamanala(sesiuniTinta) = obicei.frecventa else {
            return zile.sorted()
        }
        let peSaptamana = Dictionary(grouping: zile) { data in
            calendar.dateInterval(of: .weekOfYear, for: data)?.start ?? data
        }
        var inceputuri = Set(peSaptamana.keys)
        var rezultate: [Date: RezultatObiceiZi] = [:]
        var tinteIstorice: [Date: Int] = [:]
        for instantaneu in stare.instantaneeZilnice {
            guard let data = instantaneu.zi.data(in: calendar),
                  let saptamana = calendar.dateInterval(of: .weekOfYear, for: data)?.start,
                  let intrare = instantaneu.intrari.first(where: { $0.obiceiID == obicei.id }) else { continue }
            if let rezultat = intrare.rezultatSaptamanal { rezultate[saptamana] = rezultat }
            if case let .saptamanala(tinta)? = intrare.frecventa { tinteIstorice[saptamana] = tinta }
        }
        inceputuri.formUnion(rezultate.keys)
        return inceputuri.filter { inceput in
            if let rezultat = rezultate[inceput] { return rezultat == .completat }
            let tinta = tinteIstorice[inceput] ?? sesiuniTinta
            return (peSaptamana[inceput]?.count ?? 0) >= tinta
        }.sorted()
    }

    private static func zileReusite(
        pentru obicei: Obicei,
        in stare: StareObiceiuri,
        panaLa azi: Date,
        calendar: Calendar
    ) -> Set<Date> {
        let inceput = calendar.startOfDay(for: obicei.dataCrearii)
        switch obicei.tip {
        case .pozitiv:
            return Set(stare.completari.compactMap { completare in
                guard completare.obiceiID == obicei.id,
                      let data = completare.zi.data(in: calendar) else { return nil }
                let zi = calendar.startOfDay(for: data)
                return zi >= inceput && zi <= azi ? zi : nil
            })
        case .negativ:
            return Set(stare.instantaneeZilnice.compactMap { instantaneu in
                guard let data = instantaneu.zi.data(in: calendar) else { return nil }
                let zi = calendar.startOfDay(for: data)
                let evitat = instantaneu.intrari.contains {
                    $0.obiceiID == obicei.id && $0.rezultat == .evitat
                }
                return evitat && zi >= inceput && zi <= azi ? zi : nil
            })
        }
    }

    private static func serieCurenta(
        perioade: [Date],
        obicei: Obicei,
        azi: Date,
        calendar: Calendar
    ) -> Int {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: azi) else { return 0 }
        let ancora: Date
        switch obicei.frecventa {
        case .zilnica:
            let ieri = calendar.date(byAdding: .day, value: -1, to: azi) ?? azi
            guard perioade.contains(azi) || perioade.contains(ieri) else { return 0 }
            ancora = perioade.contains(azi) ? azi : ieri
        case .saptamanala:
            let saptamana = interval.start
            let anterioara = calendar.date(byAdding: .weekOfYear, value: -1, to: saptamana) ?? saptamana
            guard perioade.contains(saptamana) || perioade.contains(anterioara) else { return 0 }
            ancora = perioade.contains(saptamana) ? saptamana : anterioara
        }

        let set = Set(perioade)
        var numar = 0
        var cursor = ancora
        while set.contains(cursor) {
            numar += 1
            let unitate: Calendar.Component = obicei.frecventa == .zilnica ? .day : .weekOfYear
            guard let urmatoarea = calendar.date(byAdding: unitate, value: -1, to: cursor) else { break }
            cursor = calendar.startOfDay(for: urmatoarea)
        }
        return numar
    }

    private static func consecventa(
        pentru obicei: Obicei,
        in stare: StareObiceiuri,
        panaLa azi: Date,
        calendar: Calendar
    ) -> Double {
        if case .saptamanala = obicei.frecventa, obicei.tip == .pozitiv {
            var rezultateSaptamanale: [Date: RezultatObiceiZi] = [:]
            for instantaneu in stare.instantaneeZilnice {
                guard let data = instantaneu.zi.data(in: calendar),
                      let saptamana = calendar.dateInterval(of: .weekOfYear, for: data)?.start,
                      let intrare = instantaneu.intrari.first(where: { $0.obiceiID == obicei.id }),
                      let rezultat = intrare.rezultatSaptamanal else { continue }
                rezultateSaptamanale[saptamana] = rezultat
            }
            guard !rezultateSaptamanale.isEmpty else { return 0 }
            let reusite = rezultateSaptamanale.values.filter { $0 == .completat }.count
            return Double(reusite) / Double(rezultateSaptamanale.count)
        }

        let rezultate = stare.instantaneeZilnice.compactMap { instantaneu -> (Date, RezultatObiceiZi)? in
            guard let data = instantaneu.zi.data(in: calendar),
                  let intrare = instantaneu.intrari.first(where: { $0.obiceiID == obicei.id }),
                  intrare.tip != nil else { return nil }
            let rezultatValid: Bool
            switch (obicei.tip, intrare.rezultat) {
            case (.pozitiv, .completat), (.pozitiv, .ratat), (.negativ, .evitat), (.negativ, .abatere):
                rezultatValid = true
            default:
                rezultatValid = false
            }
            let zi = calendar.startOfDay(for: data)
            return rezultatValid && zi <= azi ? (zi, intrare.rezultat) : nil
        }
        guard !rezultate.isEmpty else { return 0 }
        let succes = rezultate.filter { $0.1 == .completat || $0.1 == .evitat }.count
        return Double(succes) / Double(rezultate.count)
    }

    private static func abateriConsecutive(
        pentru obicei: Obicei,
        in stare: StareObiceiuri,
        azi: Date,
        calendar: Calendar
    ) -> Int {
        if case .saptamanala = obicei.frecventa {
            let saptamani = Set(stare.instantaneeZilnice.compactMap { instantaneu -> Date? in
                guard let data = instantaneu.zi.data(in: calendar),
                      let intrare = instantaneu.intrari.first(where: { $0.obiceiID == obicei.id }),
                      intrare.tip == .pozitiv,
                      intrare.rezultatSaptamanal == .ratat else { return nil }
                return calendar.dateInterval(of: .weekOfYear, for: data)?.start
            })
            guard let saptamanaCurenta = calendar.dateInterval(of: .weekOfYear, for: azi)?.start,
                  var cursor = calendar.date(byAdding: .weekOfYear, value: -1, to: saptamanaCurenta) else { return 0 }
            var numar = 0
            while saptamani.contains(cursor) {
                numar += 1
                guard let urmatoarea = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { break }
                cursor = urmatoarea
            }
            return numar
        }

        if stare.instantaneeZilnice.contains(where: { instantaneu in
            guard let data = instantaneu.zi.data(in: calendar),
                  calendar.isDate(data, inSameDayAs: azi) else { return false }
            return instantaneu.intrari.contains { $0.obiceiID == obicei.id && $0.rezultat == .completat }
        }) {
            return 0
        }
        let instantanee = stare.instantaneeZilnice.compactMap { instantaneu -> (Date, RezultatObiceiZi)? in
            guard let data = instantaneu.zi.data(in: calendar),
                  let intrare = instantaneu.intrari.first(where: { $0.obiceiID == obicei.id }) else { return nil }
            return (calendar.startOfDay(for: data), intrare.rezultat)
        }.sorted { $0.0 > $1.0 }
        let ieri = calendar.date(byAdding: .day, value: -1, to: azi) ?? azi
        var ultimul = ieri
        var numar = 0
        for (zi, rezultat) in instantanee where zi <= ieri {
            guard zi == ultimul else { break }
            if rezultat != .ratat { break }
            numar += 1
            ultimul = calendar.date(byAdding: .day, value: -1, to: zi) ?? zi
        }
        return numar
    }
}
