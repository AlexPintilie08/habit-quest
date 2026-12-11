import Foundation

public struct PragMilestoneObicei: Equatable, Sendable {
    public let reusiteNecesare: Int
    public let nivel: Int
    public let recompensaXPPersonaj: Int
}

public struct NivelPersonajXP: Equatable, Sendable {
    public let nivel: Int
    public let xpInNivel: Int
    public let xpUrmatorulNivel: Int
}

public enum ConfiguratieExperientaHabitQuest {
    public static let versiune = 2
    public static let xpPerPerioadaReusita = 10
    public static let praguriHabit: [PragMilestoneObicei] = [
        PragMilestoneObicei(reusiteNecesare: 3, nivel: 1, recompensaXPPersonaj: 50),
        PragMilestoneObicei(reusiteNecesare: 7, nivel: 2, recompensaXPPersonaj: 100),
        PragMilestoneObicei(reusiteNecesare: 14, nivel: 3, recompensaXPPersonaj: 200),
        PragMilestoneObicei(reusiteNecesare: 30, nivel: 4, recompensaXPPersonaj: 400),
        PragMilestoneObicei(reusiteNecesare: 66, nivel: 5, recompensaXPPersonaj: 800),
        PragMilestoneObicei(reusiteNecesare: 150, nivel: 6, recompensaXPPersonaj: 1_600)
    ]

    public static func xpUrmatorulNivelPersonaj(nivel: Int) -> Int {
        100 + 50 * max(0, nivel - 1)
    }

    public static func nivelPersonaj(pentru experienta: Int) -> NivelPersonajXP {
        var xpRamas = max(0, experienta)
        var nivel = 1
        var necesar = xpUrmatorulNivelPersonaj(nivel: nivel)
        while xpRamas >= necesar {
            xpRamas -= necesar
            nivel += 1
            necesar = xpUrmatorulNivelPersonaj(nivel: nivel)
        }
        return NivelPersonajXP(nivel: nivel, xpInNivel: xpRamas, xpUrmatorulNivel: necesar)
    }
}

public struct EvenimentMilestoneObicei: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let obiceiID: UUID
    public var numeObicei: String
    public let nivelObicei: Int
    public var categorie: CategorieObicei?
    public let xpPersonaj: Int
    public var data: Date
    public var esteActiv: Bool

    public var familieCosmetica: FamilieCosmetica? { categorie?.familieCosmetica }

    public init(
        obiceiID: UUID,
        numeObicei: String,
        nivelObicei: Int,
        categorie: CategorieObicei?,
        xpPersonaj: Int,
        data: Date,
        esteActiv: Bool = true
    ) {
        id = Self.identificator(obiceiID: obiceiID, nivel: nivelObicei)
        self.obiceiID = obiceiID
        self.numeObicei = numeObicei
        self.nivelObicei = nivelObicei
        self.categorie = categorie
        self.xpPersonaj = xpPersonaj
        self.data = data
        self.esteActiv = esteActiv
    }

    public static func identificator(obiceiID: UUID, nivel: Int) -> String {
        "habit-\(obiceiID.uuidString.lowercased())-milestone-\(nivel)"
    }
}

public struct ProgresExperientaObicei: Equatable, Identifiable, Sendable {
    public let obiceiID: UUID
    public let nume: String
    public let categorie: CategorieObicei?
    public let perioadeReusite: Int
    public let experientaHabit: Int
    public let nivel: Int
    public let pragUrmator: Int?
    public let progresUrmator: Double
    public let evenimenteMilestone: [EvenimentMilestoneObicei]

    public var id: UUID { obiceiID }
}

public enum MotorExperientaObiceiuri {
    private struct ContextZi {
        let obiceiID: UUID
        let zi: ZiCalendaristica
        let data: Date
        let nume: String?
        let tip: TipObicei
        let frecventa: FrecventaObicei
        let categorie: CategorieObicei?
        let rezultat: RezultatObiceiZi?
    }

    private struct Reusita {
        let idPerioada: String
        let data: Date
        let nume: String
        let categorie: CategorieObicei?
    }

    public static func calculeaza(
        din stare: StareObiceiuri,
        la data: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ProgresExperientaObicei] {
        let azi = calendar.startOfDay(for: data)
        var obiceiuriDupaID: [UUID: Obicei] = [:]
        for obicei in stare.obiceiuri { obiceiuriDupaID[obicei.id] = obicei }

        var contexte: [UUID: [String: ContextZi]] = [:]
        for instantaneu in stare.instantaneeZilnice {
            guard let dataInstantaneului = instantaneu.zi.data(in: calendar) else { continue }
            let zi = calendar.startOfDay(for: dataInstantaneului)
            guard zi <= azi else { continue }

            for intrare in instantaneu.intrari {
                let obicei = obiceiuriDupaID[intrare.obiceiID]
                if let obicei,
                   zi < calendar.startOfDay(for: obicei.dataCrearii) { continue }
                guard let tip = intrare.tip ?? obicei?.tip,
                      let frecventa = intrare.frecventa ?? obicei?.frecventa else { continue }
                let context = ContextZi(
                    obiceiID: intrare.obiceiID,
                    zi: instantaneu.zi,
                    data: zi,
                    nume: intrare.nume ?? obicei?.nume,
                    tip: tip,
                    frecventa: frecventa,
                    categorie: intrare.categorie ?? obicei?.categorie,
                    rezultat: intrare.rezultat
                )
                contexte[intrare.obiceiID, default: [:]][instantaneu.zi.id] = context
            }
        }

        let completari = stare.completari.compactMap { completare -> (CompletareObicei, Date)? in
            guard let dataCompletarii = completare.zi.data(in: calendar) else { return nil }
            let zi = calendar.startOfDay(for: dataCompletarii)
            guard zi <= azi else { return nil }
            if let obicei = obiceiuriDupaID[completare.obiceiID],
               zi < calendar.startOfDay(for: obicei.dataCrearii) { return nil }
            return (completare, zi)
        }
        let identificatori = Set(stare.obiceiuri.map(\.id))
            .union(contexte.keys)
            .union(completari.map { $0.0.obiceiID })

        return identificatori.sorted { $0.uuidString < $1.uuidString }.map { obiceiID in
            let obicei = obiceiuriDupaID[obiceiID]
            let contextZilnic = contexte[obiceiID, default: [:]]
            let reusite = calculeazaReusite(
                pentru: obiceiID,
                obicei: obicei,
                contexte: contextZilnic,
                completari: completari.filter { $0.0.obiceiID == obiceiID },
                calendar: calendar
            )
            let praguriAtingse = ConfiguratieExperientaHabitQuest.praguriHabit.filter {
                reusite.count >= $0.reusiteNecesare
            }
            let nivel = praguriAtingse.last?.nivel ?? 0
            let pragUrmator = ConfiguratieExperientaHabitQuest.praguriHabit.first {
                reusite.count < $0.reusiteNecesare
            }
            let pragAnterior = ConfiguratieExperientaHabitQuest.praguriHabit.last {
                reusite.count >= $0.reusiteNecesare
            }?.reusiteNecesare ?? 0
            let progresUrmator = pragUrmator.map { prag in
                Double(reusite.count - pragAnterior) / Double(prag.reusiteNecesare - pragAnterior)
            } ?? 1
            let evenimente = praguriAtingse.compactMap { prag -> EvenimentMilestoneObicei? in
                guard reusite.indices.contains(prag.reusiteNecesare - 1) else { return nil }
                let reusita = reusite[prag.reusiteNecesare - 1]
                return EvenimentMilestoneObicei(
                    obiceiID: obiceiID,
                    numeObicei: reusita.nume,
                    nivelObicei: prag.nivel,
                    categorie: reusita.categorie ?? obicei?.categorie,
                    xpPersonaj: prag.recompensaXPPersonaj,
                    data: reusita.data
                )
            }
            return ProgresExperientaObicei(
                obiceiID: obiceiID,
                nume: obicei?.nume ?? contextZilnic.values
                    .sorted { $0.data < $1.data }
                    .compactMap(\.nume)
                    .last ?? "Obicei arhivat",
                categorie: obicei?.categorie ?? reusite.last?.categorie,
                perioadeReusite: reusite.count,
                experientaHabit: reusite.count * ConfiguratieExperientaHabitQuest.xpPerPerioadaReusita,
                nivel: nivel,
                pragUrmator: pragUrmator?.reusiteNecesare,
                progresUrmator: min(max(progresUrmator, 0), 1),
                evenimenteMilestone: evenimente
            )
        }
    }

    private static func calculeazaReusite(
        pentru obiceiID: UUID,
        obicei: Obicei?,
        contexte: [String: ContextZi],
        completari: [(CompletareObicei, Date)],
        calendar: Calendar
    ) -> [Reusita] {
        var reusite: [String: Reusita] = [:]
        var sesiuniSaptamanale: [String: [String: (Date, ContextZi)]] = [:]
        var zileEvitareSaptamanale: [String: [String: ContextZi]] = [:]
        var tinteSaptamanale: [String: (Int, Date)] = [:]

        for context in contexte.values {
            guard case let .saptamanala(tinta) = context.frecventa,
                  let inceput = calendar.dateInterval(of: .weekOfYear, for: context.data)?.start else { continue }
            let id = "week-\(ZiCalendaristica(data: inceput, calendar: calendar).id)"
            if let tintaExistenta = tinteSaptamanale[id], tintaExistenta.1 > context.data { continue }
            tinteSaptamanale[id] = (tinta, context.data)
        }

        for (completare, dataCompletarii) in completari {
            let zi = completare.zi
            let context = contexte[zi.id] ?? contextImplicit(
                pentru: obiceiID,
                obicei: obicei,
                zi: zi,
                data: dataCompletarii
            )
            guard let context, context.tip == .pozitiv else { continue }

            switch context.frecventa {
            case .zilnica:
                guard context.rezultat == nil || context.rezultat == .completat else { continue }
                let id = "day-\(zi.id)"
                reusite[id] = Reusita(
                    idPerioada: id,
                    data: dataCompletarii,
                    nume: context.nume ?? obicei?.nume ?? "Obicei arhivat",
                    categorie: context.categorie
                )
            case .saptamanala:
                guard context.rezultat == nil || context.rezultat == .completat,
                      let inceput = calendar.dateInterval(of: .weekOfYear, for: dataCompletarii)?.start else { continue }
                let id = "week-\(ZiCalendaristica(data: inceput, calendar: calendar).id)"
                sesiuniSaptamanale[id, default: [:]][zi.id] = (dataCompletarii, context)
                actualizeazaTintaSaptamanala(
                    pentru: id,
                    frecventa: context.frecventa,
                    data: context.data,
                    in: &tinteSaptamanale
                )
            }
        }

        for (ziID, context) in contexte {
            guard context.tip == .negativ else { continue }
            switch context.frecventa {
            case .zilnica:
                guard context.rezultat == .evitat else { continue }
                let id = "day-\(ziID)"
                reusite[id] = Reusita(
                    idPerioada: id,
                    data: context.data,
                    nume: context.nume ?? obicei?.nume ?? "Obicei arhivat",
                    categorie: context.categorie
                )
            case .saptamanala:
                guard context.rezultat == .evitat,
                      let inceput = calendar.dateInterval(of: .weekOfYear, for: context.data)?.start else { continue }
                let id = "week-\(ZiCalendaristica(data: inceput, calendar: calendar).id)"
                zileEvitareSaptamanale[id, default: [:]][context.zi.id] = context
            }
        }

        for (id, sesiuniDupaZi) in sesiuniSaptamanale {
            guard let tinta = tinteSaptamanale[id]?.0 else { continue }
            let sesiuniSortate = sesiuniDupaZi.values.sorted { $0.0 < $1.0 }
            guard sesiuniSortate.count >= tinta else { continue }
            let sesiuneReusita = sesiuniSortate[tinta - 1]
            let nume = sesiuneReusita.1.nume ?? obicei?.nume ?? "Obicei arhivat"
            let perioada = Reusita(
                idPerioada: id,
                data: sesiuneReusita.0,
                nume: nume,
                categorie: sesiuneReusita.1.categorie
            )
            reusite[id] = perioada
        }

        for (id, zile) in zileEvitareSaptamanale {
            guard let tinta = tinteSaptamanale[id]?.0 else { continue }
            let zileSortate = zile.values.sorted { $0.data < $1.data }
            guard zileSortate.count >= tinta else { continue }
            let ziReusita = zileSortate[tinta - 1]
            reusite[id] = Reusita(
                idPerioada: id,
                data: ziReusita.data,
                nume: ziReusita.nume ?? obicei?.nume ?? "Obicei arhivat",
                categorie: ziReusita.categorie
            )
        }

        return reusite.values.sorted {
            if $0.data != $1.data { return $0.data < $1.data }
            return $0.idPerioada < $1.idPerioada
        }
    }

    private static func contextImplicit(
        pentru obiceiID: UUID,
        obicei: Obicei?,
        zi: ZiCalendaristica,
        data: Date
    ) -> ContextZi? {
        guard let obicei else { return nil }
        return ContextZi(
            obiceiID: obiceiID,
            zi: zi,
            data: data,
            nume: obicei.nume,
            tip: obicei.tip,
            frecventa: obicei.frecventa,
            categorie: obicei.categorie,
            rezultat: nil
        )
    }

    private static func actualizeazaTintaSaptamanala(
        pentru id: String,
        frecventa: FrecventaObicei,
        data: Date,
        in tinte: inout [String: (Int, Date)]
    ) {
        guard case let .saptamanala(tinta) = frecventa else { return }
        if let tintaExistenta = tinte[id], tintaExistenta.1 > data { return }
        tinte[id] = (tinta, data)
    }
}
