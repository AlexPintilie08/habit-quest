import Foundation

extension MotorProgresie {
    func actualizeazaRaport(la data: Date) {
        let xp = experienta(din: starePersistenta)
        let nivel = nivelPentru(xp)
        let completariActive = starePersistenta.evenimenteCompletare.filter(\.esteActiv)
        let prag7 = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: data)) ?? data
        let prag30 = calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: data)) ?? data
        let ultimele7 = completariActive.filter { dateaza($0.zi, dupaSauLa: prag7) }.count
        let ultimele30 = completariActive.filter { dateaza($0.zi, dupaSauLa: prag30) }.count
        let streakuri = calculeazaStreakuri(din: stareObiceiuriCurenta, panaLa: data)
        let resurse = calculeazaResurse(din: starePersistenta, completariActive: completariActive.count)
        let activitate7 = calculeazaActivitate(
            completari: completariActive,
            milestoneuri: starePersistenta.evenimenteMilestoneObicei.filter(\.esteActiv),
            zile: 7,
            panaLa: data
        )
        let activitate30 = calculeazaActivitate(
            completari: completariActive,
            milestoneuri: starePersistenta.evenimenteMilestoneObicei.filter(\.esteActiv),
            zile: 30,
            panaLa: data
        )
        let istoricZilnic = Dictionary(grouping: starePersistenta.evenimenteCompletare, by: \.zi.id)
            .values
            .compactMap { evenimente -> ZiProgresie? in
                guard let zi = evenimente.first?.zi.data(in: calendar) else { return nil }
                return ZiProgresie(
                    zi: calendar.startOfDay(for: zi),
                    completariActive: evenimente.filter(\.esteActiv).count,
                    evenimenteIstorice: evenimente.count
                )
            }
            .sorted { $0.zi < $1.zi }

        raport = RaportProgresie(
            experientaTotala: xp,
            nivel: nivel.nivel,
            experientaInNivel: nivel.inNivel,
            experientaUrmatorNivel: nivel.pentruUrmator,
            progresNivel: Double(nivel.inNivel) / Double(nivel.pentruUrmator),
            completariActive: completariActive.count,
            completariIstorice: max(starePersistenta.completariIstoriceMaxime, completariActive.count),
            completariUltimele7Zile: ultimele7,
            completariUltimele30Zile: ultimele30,
            streakCurent: streakuri.curent,
            streakRecord: starePersistenta.streakRecord,
            zilePerfecte: starePersistenta.zilePerfecte.count,
            resurse: resurse,
            activitateUltimele7Zile: activitate7,
            activitateUltimele30Zile: activitate30,
            rataCompletare7Zile: rataCompletare(in: activitate7),
            rataCompletare30Zile: rataCompletare(in: activitate30),
            istoricZilnic: istoricZilnic,
            seriiObiceiuri: calculeazaSeriiObiceiuri(panaLa: data),
            statisticiCategorii: CategorieObicei.allCases.map { categorie in
                let evenimente = completariActive.filter { $0.categorie == categorie }
                let milestoneuri = starePersistenta.evenimenteMilestoneObicei.filter {
                    $0.esteActiv && $0.categorie == categorie
                }
                return StatisticaCategorieProgresie(
                    categorie: categorie,
                    experienta: milestoneuri.reduce(0) { $0 + $1.xpPersonaj },
                    completari: evenimente.count
                )
            }
        )
    }

    private func calculeazaActivitate(
        completari evenimente: [EvenimentCompletare],
        milestoneuri: [EvenimentMilestoneObicei],
        zile numarZile: Int,
        panaLa data: Date
    ) -> [PunctActivitateProgresie] {
        let azi = calendar.startOfDay(for: data)
        guard let inceput = calendar.date(byAdding: .day, value: 1 - numarZile, to: azi) else { return [] }
        let completariDupaZi = Dictionary(grouping: evenimente) { $0.zi.id }
        let xpDupaZi = Dictionary(grouping: milestoneuri) {
            ZiCalendaristica(data: $0.data, calendar: calendar).id
        }

        return (0..<numarZile).compactMap { offset in
            guard let zi = calendar.date(byAdding: .day, value: offset, to: inceput) else { return nil }
            let ziID = ZiCalendaristica(data: zi, calendar: calendar).id
            return PunctActivitateProgresie(
                zi: zi,
                completari: completariDupaZi[ziID, default: []].count,
                experienta: xpDupaZi[ziID, default: []].reduce(0) { $0 + $1.xpPersonaj }
            )
        }
    }

    private func rataCompletare(in activitate: [PunctActivitateProgresie]) -> Double {
        let obiceiuriActive = stareObiceiuriCurenta.obiceiuri.filter(\.esteActiv)
        let zile = activitate.map { calendar.startOfDay(for: $0.zi) }
        let completari = Set(stareObiceiuriCurenta.completari.map(\.id))
        var completariProgramate = 0
        var totalProgramat = 0.0

        for obicei in obiceiuriActive {
            let zileActive = zile.filter {
                calendar.startOfDay(for: obicei.dataCrearii) <= $0
            }

            completariProgramate += zileActive.filter { zi in
                completari.contains(
                    CompletareObicei(
                        obiceiID: obicei.id,
                        zi: ZiCalendaristica(data: zi, calendar: calendar)
                    ).id
                )
            }.count

            switch obicei.frecventa {
            case .zilnica:
                totalProgramat += Double(zileActive.count)
            case let .saptamanala(sesiuniTinta):
                var zilePeSaptamana: [Date: Int] = [:]
                for zi in zileActive {
                    guard let inceputSaptamana = calendar.dateInterval(of: .weekOfYear, for: zi)?.start else {
                        continue
                    }
                    zilePeSaptamana[inceputSaptamana, default: 0] += 1
                }
                totalProgramat += zilePeSaptamana.values.reduce(0.0) {
                    $0 + Double($1 * sesiuniTinta) / 7
                }
            }
        }

        guard totalProgramat > 0 else { return 0 }
        return min(Double(completariProgramate) / totalProgramat, 1)
    }

    private func calculeazaSeriiObiceiuri(panaLa data: Date) -> [SerieObiceiProgresie] {
        stareObiceiuriCurenta.obiceiuri.filter(\.esteActiv).map { obicei in
            let completari = stareObiceiuriCurenta.completari.filter { completare in
                guard completare.obiceiID == obicei.id,
                      let zi = completare.zi.data(in: calendar) else { return false }
                return calendar.startOfDay(for: zi) <= calendar.startOfDay(for: data)
            }
            switch obicei.frecventa {
            case .zilnica:
                let zile = Set(completari.map(\.zi)).compactMap { $0.data(in: calendar) }
                    .map { calendar.startOfDay(for: $0) }.sorted()
                let serii = lungimiSerii(zile)
                let azi = calendar.startOfDay(for: data)
                let ultimaZi = zile.contains { calendar.isDate($0, inSameDayAs: azi) }
                    ? azi : (calendar.date(byAdding: .day, value: -1, to: azi) ?? azi)
                let curenta = numaraZileConsecutive(in: zile, panaLa: ultimaZi)
                return SerieObiceiProgresie(id: obicei.id, nume: obicei.nume, serieCurenta: curenta, record: serii, unitate: "zile")
            case let .saptamanala(sesiuniTinta):
                let saptamani = Set(completari.compactMap { completare -> Date? in
                    guard let zi = completare.zi.data(in: calendar) else { return nil }
                    return calendar.dateInterval(of: .weekOfYear, for: zi)?.start
                }).sorted()
                let obiectiveAtinghe = saptamani.filter { inceput in
                    guard let interval = calendar.dateInterval(of: .weekOfYear, for: inceput) else { return false }
                    return completari.filter { completare in
                        guard let zi = completare.zi.data(in: calendar) else { return false }
                        return interval.contains(zi)
                    }.count >= sesiuniTinta
                }
                let record = lungimiSaptamani(obiectiveAtinghe)
                let inceputSaptamanaCurenta = calendar.dateInterval(of: .weekOfYear, for: data)?.start
                let curenta = inceputSaptamanaCurenta.map { inceput in
                    if obiectiveAtinghe.contains(where: { calendar.isDate($0, inSameDayAs: inceput) }) {
                        return numaraSaptamaniConsecutive(in: obiectiveAtinghe, panaLa: inceput)
                    }
                    guard let saptamanaAnterioara = calendar.date(byAdding: .weekOfYear, value: -1, to: inceput) else { return 0 }
                    return numaraSaptamaniConsecutive(in: obiectiveAtinghe, panaLa: saptamanaAnterioara)
                } ?? 0
                return SerieObiceiProgresie(id: obicei.id, nume: obicei.nume, serieCurenta: curenta, record: record, unitate: "săptămâni")
            }
        }
    }

    private func lungimiSerii(_ zile: [Date]) -> Int {
        var record = 0
        var serie = 0
        var anterioara: Date?
        for zi in zile {
            if let anterioara,
               let urmatoarea = calendar.date(byAdding: .day, value: 1, to: anterioara),
               calendar.isDate(zi, inSameDayAs: urmatoarea) {
                serie += 1
            } else {
                serie = 1
            }
            record = max(record, serie)
            anterioara = zi
        }
        return record
    }

    private func lungimiSaptamani(_ saptamani: [Date]) -> Int {
        var record = 0
        var serie = 0
        var anterioara: Date?
        for saptamana in saptamani {
            if let anterioara,
               let urmatoarea = calendar.date(byAdding: .weekOfYear, value: 1, to: anterioara),
               calendar.isDate(saptamana, inSameDayAs: urmatoarea) {
                serie += 1
            } else {
                serie = 1
            }
            record = max(record, serie)
            anterioara = saptamana
        }
        return record
    }

    private func numaraZileConsecutive(in zile: [Date], panaLa ultimaZi: Date) -> Int {
        var cursor = ultimaZi
        var rezultat = 0
        while zile.contains(where: { calendar.isDate($0, inSameDayAs: cursor) }) {
            rezultat += 1
            guard let ziAnterioara = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = ziAnterioara
        }
        return rezultat
    }

    private func numaraSaptamaniConsecutive(in saptamani: [Date], panaLa ultimaSaptamana: Date) -> Int {
        var cursor = ultimaSaptamana
        var rezultat = 0
        while saptamani.contains(where: { calendar.isDate($0, inSameDayAs: cursor) }) {
            rezultat += 1
            guard let anterioara = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { break }
            cursor = anterioara
        }
        return rezultat
    }

    func experienta(din stare: StareProgresie) -> Int {
        stare.evenimenteMilestoneObicei
            .filter(\.esteActiv)
            .reduce(0) { $0 + $1.xpPersonaj }
    }

    private func calculeazaResurse(din stare: StareProgresie, completariActive: Int) -> ResurseProgresie {
        let misiuni = stare.recompenseMisiuni.reduce(into: ResurseProgresie()) { total, recompensa in
            total.aur += recompensa.resurse.aur
            total.lemn += recompensa.resurse.lemn
            total.piatra += recompensa.resurse.piatra
            total.cristale += recompensa.resurse.cristale
        }
        let bonusZile = stare.zilePerfecte.count
        let bonusStreak = stare.milestonesStreak
        let castigate = ResurseProgresie(
            aur: completariActive * 5 + bonusZile * 15 + bonusStreak.count * 10 + misiuni.aur,
            lemn: completariActive / 5 + bonusZile + bonusStreak.count / 2 + misiuni.lemn,
            piatra: completariActive / 10 + bonusStreak.filter { $0 >= 14 }.count + misiuni.piatra,
            cristale: bonusStreak.filter { $0 >= 14 }.count + misiuni.cristale
        )
        let cheltuite = stare.cheltuieli.reduce(into: ResurseProgresie()) { total, cheltuiala in
            total.aur += cheltuiala.resurse.aur
            total.lemn += cheltuiala.resurse.lemn
            total.piatra += cheltuiala.resurse.piatra
            total.cristale += cheltuiala.resurse.cristale
        }
        return ResurseProgresie(
            aur: max(0, castigate.aur - cheltuite.aur),
            lemn: max(0, castigate.lemn - cheltuite.lemn),
            piatra: max(0, castigate.piatra - cheltuite.piatra),
            cristale: max(0, castigate.cristale - cheltuite.cristale)
        )
    }

    func nivelPentru(_ xp: Int) -> (nivel: Int, inNivel: Int, pentruUrmator: Int) {
        let nivel = ConfiguratieExperientaHabitQuest.nivelPersonaj(pentru: xp)
        return (nivel.nivel, nivel.xpInNivel, nivel.xpUrmatorulNivel)
    }

    func inregistreazaZilePerfecte(in stare: inout StareProgresie, din date: StareObiceiuri, la data: Date) {
        let obiceiuriZilnice = date.obiceiuri.filter { $0.esteActiv && $0.frecventa == .zilnica }
        guard !obiceiuriZilnice.isEmpty else { return }
        let completari = Set(date.completari.map(\.id))
        let zi = ZiCalendaristica(data: data, calendar: calendar)
        let programate = obiceiuriZilnice.filter {
            calendar.startOfDay(for: $0.dataCrearii) <= calendar.startOfDay(for: data)
        }
        guard !programate.isEmpty,
              programate.allSatisfy({ completari.contains(CompletareObicei(obiceiID: $0.id, zi: zi).id) }) else {
            return
        }
        stare.zilePerfecte.insert(zi.id)
    }

    func calculeazaStreakuri(
        din stare: StareObiceiuri,
        panaLa data: Date
    ) -> (curent: Int, record: Int) {
        let iduriZilnice = Set(stare.obiceiuri.filter { $0.esteActiv && $0.frecventa == .zilnica }.map(\.id))
        guard !iduriZilnice.isEmpty else { return (0, 0) }
        let astazi = calendar.startOfDay(for: data)
        let zile = Set(stare.completari.filter { iduriZilnice.contains($0.obiceiID) }.map(\.zi))
            .compactMap { $0.data(in: calendar) }
            .filter { calendar.startOfDay(for: $0) <= astazi }
            .map { calendar.startOfDay(for: $0) }
            .sorted()

        var record = 0
        var serie = 0
        var ziAnterioara: Date?
        for zi in zile {
            if let ziAnterioara,
               let ziUrmatoare = calendar.date(byAdding: .day, value: 1, to: ziAnterioara),
               calendar.isDate(zi, inSameDayAs: ziUrmatoare) {
                serie += 1
            } else {
                serie = 1
            }
            record = max(record, serie)
            ziAnterioara = zi
        }

        var cursor = zile.contains(where: { calendar.isDate($0, inSameDayAs: astazi) })
            ? astazi
            : (calendar.date(byAdding: .day, value: -1, to: astazi) ?? astazi)
        var curent = 0
        while zile.contains(where: { calendar.isDate($0, inSameDayAs: cursor) }) {
            curent += 1
            guard let ieri = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = ieri
        }
        return (curent, record)
    }

    private func dateaza(_ zi: ZiCalendaristica, dupaSauLa prag: Date) -> Bool {
        guard let data = zi.data(in: calendar) else { return false }
        return calendar.startOfDay(for: data) >= calendar.startOfDay(for: prag)
    }

    func costCladire(nivelUrmator: Int) -> ResurseProgresie? {
        switch nivelUrmator {
        case 1: ResurseProgresie(aur: 15, lemn: 3)
        case 2: ResurseProgresie(aur: 35, lemn: 5, piatra: 3)
        case 3: ResurseProgresie(aur: 70, lemn: 8, piatra: 6, cristale: 1)
        default: nil
        }
    }

    var pragExperientaRegiuni: [(id: String, titlu: String, descriere: String, prag: Int)] {
        [
            ("inceput", "Începutul", "Primii pași pe drumul aventurii.", 0),
            ("padurea-soaptelor", "Pădurea Șoaptelor", "O cărare care se deschide prin consecvență.", 250),
            ("valea-disciplinei", "Valea Disciplinei", "Un ținut pentru ritmuri care prind rădăcini.", 600),
            ("muntii-cristal", "Munții de Cristal", "Drumul urcă odată cu experiența acumulată.", 1100),
            ("ruinele-vechi", "Ruinele Vechi", "Urmele pașilor trecuți devin călăuză.", 1800),
            ("citadela", "Citadela", "Capătul cunoscut al hărții de azi.", 2800)
        ]
    }

    func identificatorSaptamana(_ data: Date) -> String {
        let componente = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: data)
        return "\(componente.yearForWeekOfYear ?? 0)-\(componente.weekOfYear ?? 0)"
    }

    @discardableResult
    func salveaza(_ stareNoua: StareProgresie) -> Bool {
        guard let date = try? JSONEncoder().encode(stareNoua) else {
            mesajEroare = "Progresul jocului nu a putut fi salvat."
            return false
        }
        defaults.set(date, forKey: Self.cheiePersistenta)
        starePersistenta = stareNoua
        evenimenteMilestoneObicei = stareNoua.evenimenteMilestoneObicei
        if stareNoua.versiuneExperienta == 0 {
            progresExperientaObiceiuri = []
        }
        mesajEroare = nil
        actualizeazaRaport(la: dataCurenta())
        return true
    }
}
