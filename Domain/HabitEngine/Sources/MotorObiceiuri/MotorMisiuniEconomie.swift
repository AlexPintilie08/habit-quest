import Foundation

extension MotorProgresie {
    public var misiuni: [MisiuneProgresie] {
        misiuni(la: dataCurenta())
    }

    public var realizari: [RealizareProgresie] {
        let total = raport.completariIstorice
        let definitii: [(String, String, String, String, Int, Int)] = [
            ("primii-pasi", "Primii pași", "Prima completare înregistrată.", "checkmark.circle", total, 1),
            ("10-completari", "Ritm format", "Zece completări în istoricul tău.", "figure.walk", total, 10),
            ("100-completari", "Consecvență", "O sută de completări înregistrate.", "flame", total, 100),
            ("zi-perfecta", "Zi completă", "Ai încheiat o zi cu toate obiceiurile zilnice.", "sun.max", raport.zilePerfecte, 1),
            ("streak-7", "O săptămână", "Ai menținut o serie de șapte zile.", "calendar", raport.streakRecord, 7),
            ("nivel-5", "Aventurier", "Ai ajuns la nivelul cinci.", "person.crop.circle.badge.checkmark", raport.nivel, 5),
            ("constructor", "Constructor", "Ai dezvoltat prima clădire.", "hammer", niveluriCladiri.values.max() ?? 0, 1),
            ("explorator", "Explorator", "Ai vizitat prima regiune.", "map", starePersistenta.regiuniExplorate.count, 1)
        ]

        return definitii.map { definitie in
            RealizareProgresie(
                id: definitie.0,
                titlu: definitie.1,
                descriere: definitie.2,
                simbol: definitie.3,
                progres: min(definitie.4, definitie.5),
                obiectiv: definitie.5,
                esteDeblocata: starePersistenta.realizari.contains(definitie.0)
            )
        }
    }

    public var tranzactii: [TranzactieProgresie] {
        let evenimenteCompletare = starePersistenta.evenimenteCompletare.compactMap { eveniment -> TranzactieProgresie? in
            guard eveniment.esteActiv, let data = eveniment.zi.data(in: calendar) else { return nil }
            return TranzactieProgresie(
                id: "completare-\(eveniment.id)",
                titlu: "Completare obicei",
                detalii: "5 aur",
                data: data,
                resurse: ResurseProgresie(aur: 5),
                esteCheltuiala: false
            )
        }
        let recompense = starePersistenta.recompenseMisiuni.map { recompensa in
            TranzactieProgresie(
                id: "recompensa-\(recompensa.id)",
                titlu: titluRecompensa(recompensa.id),
                detalii: sumarResurse(recompensa.resurse),
                data: recompensa.data,
                resurse: recompensa.resurse,
                esteCheltuiala: false
            )
        }
        let milestoneuri = starePersistenta.evenimenteMilestoneObicei.map { eveniment in
            TranzactieProgresie(
                id: eveniment.id,
                titlu: "Habit Level \(eveniment.nivelObicei) · \(eveniment.numeObicei)",
                detalii: eveniment.esteActiv
                    ? "+\(eveniment.xpPersonaj) Character XP"
                    : "Recompensă retrasă · \(eveniment.xpPersonaj) XP",
                data: eveniment.data,
                resurse: ResurseProgresie(),
                esteCheltuiala: false
            )
        }
        let cheltuieli = starePersistenta.cheltuieli.map { cheltuiala in
            TranzactieProgresie(
                id: cheltuiala.id,
                titlu: "\(cheltuiala.cladire.titlu) · nivelul \(cheltuiala.nivel)",
                detalii: "−\(sumarResurse(cheltuiala.resurse))",
                data: cheltuiala.data,
                resurse: cheltuiala.resurse,
                esteCheltuiala: true
            )
        }
        return (evenimenteCompletare + milestoneuri + recompense + cheltuieli)
            .sorted { $0.data > $1.data }
            .prefix(12)
            .map { $0 }
    }

    public var regiuni: [RegiuneProgresie] {
        let xp = raport.experientaTotala
        let regiuni = pragExperientaRegiuni
        return regiuni.map { regiune in
            RegiuneProgresie(
                id: regiune.id,
                titlu: regiune.titlu,
                descriere: regiune.descriere,
                experientaNecesara: regiune.prag,
                esteDeblocata: starePersistenta.regiuniDeblocate.contains(regiune.id) || xp >= regiune.prag,
                esteExplorata: starePersistenta.regiuniExplorate.contains(regiune.id)
            )
        }
    }

    public var cladiri: [StareCladireProgresie] {
        CladireSat.allCases.map { cladire in
            let nivel = niveluriCladiri[cladire.id, default: 0]
            return StareCladireProgresie(
                cladire: cladire,
                nivel: nivel,
                costUrmator: costCladire(nivelUrmator: nivel + 1)
            )
        }
    }

    public func revendicaMisiune(_ id: String) -> Bool {
        guard let misiune = misiuni.first(where: { $0.id == id }),
              misiune.esteCompletata,
              !misiune.esteRevendicata else {
            return false
        }

        var stareNoua = starePersistenta
        stareNoua.recompenseMisiuni.append(
            RecompensaMisiune(
                id: id,
                xp: 0,
                resurse: misiune.recompensa,
                data: dataCurenta()
            )
        )
        guard salveaza(stareNoua) else { return false }
        reconciliaza(cu: stareObiceiuriCurenta)
        return true
    }

    @discardableResult
    public func exploreazaRegiunea(_ id: String) -> Bool {
        guard let regiune = regiuni.first(where: { $0.id == id }),
              regiune.esteDeblocata,
              !starePersistenta.regiuniExplorate.contains(id) else {
            return false
        }
        var stareNoua = starePersistenta
        stareNoua.regiuniExplorate.insert(id)
        stareNoua.realizari.insert("explorator")
        let index = pragExperientaRegiuni.firstIndex { $0.id == id } ?? 0
        stareNoua.recompenseMisiuni.append(
            RecompensaMisiune(
                id: "explorare-\(id)",
                xp: 0,
                resurse: ResurseProgresie(aur: 5 + index * 5, lemn: index > 0 ? 1 : 0),
                data: dataCurenta()
            )
        )
        guard salveaza(stareNoua) else { return false }
        reconciliaza(cu: stareObiceiuriCurenta)
        return true
    }

    @discardableResult
    public func imbunatateste(_ cladire: CladireSat) -> Bool {
        let nivel = niveluriCladiri[cladire.id, default: 0]
        guard nivel < 3,
              let cost = costCladire(nivelUrmator: nivel + 1),
              raport.resurse.poateAcoperi(cost) else {
            return false
        }

        var stareNoua = starePersistenta
        stareNoua.cheltuieli.append(
            CheltuialaProgresie(
                id: UUID().uuidString,
                cladire: cladire,
                nivel: nivel + 1,
                resurse: cost,
                data: dataCurenta()
            )
        )
        stareNoua.niveluriCladiri[cladire.id] = nivel + 1
        stareNoua.realizari.insert("constructor")
        return salveaza(stareNoua)
    }

    private var niveluriCladiri: [String: Int] { starePersistenta.niveluriCladiri }

    private func sumarResurse(_ resurse: ResurseProgresie) -> String {
        [
            (resurse.aur, "aur"),
            (resurse.lemn, "lemn"),
            (resurse.piatra, "piatră"),
            (resurse.cristale, "cristale")
        ]
        .filter { $0.0 > 0 }
        .map { "\($0.0) \($0.1)" }
        .joined(separator: " · ")
    }

    private func titluRecompensa(_ id: String) -> String {
        if id.hasPrefix("explorare-") { return "Regiune explorată" }
        if id.hasPrefix("nivel-recompensa-") { return "Recompensă de nivel" }
        return "Misiune revendicată"
    }

    private func misiuni(la data: Date) -> [MisiuneProgresie] {
        let active = stareObiceiuriCurenta.obiceiuri.filter(\.esteActiv)
        let zilnice = active.filter { $0.frecventa == .zilnica }
        let zi = ZiCalendaristica(data: data, calendar: calendar)
        let completari = Set(stareObiceiuriCurenta.completari.map(\.id))
        let completariAzi = zilnice.filter {
            completari.contains(CompletareObicei(obiceiID: $0.id, zi: zi).id)
        }.count
        let saptamana = calendar.dateInterval(of: .weekOfYear, for: data)
        let completariSaptamana = stareObiceiuriCurenta.completari.filter { completare in
            guard let dataCompletarii = completare.zi.data(in: calendar),
                  let saptamana else { return false }
            return saptamana.contains(dataCompletarii)
        }.count

        var rezultate: [MisiuneProgresie] = []
        if !zilnice.isEmpty {
            let obiectiv = min(3, zilnice.count)
            rezultate.append(misiune(
                id: "zilnica-3-\(zi.id)",
                titlu: "Trei pași înainte",
                descriere: "Completează obiceiurile zilnice de azi.",
                progres: completariAzi,
                obiectiv: obiectiv,
                recompensa: ResurseProgresie(aur: 10)
            ))
            rezultate.append(misiune(
                id: "zi-completa-\(zi.id)",
                titlu: "Zi completă",
                descriere: "Încheie toate obiceiurile zilnice programate.",
                progres: completariAzi,
                obiectiv: zilnice.count,
                recompensa: ResurseProgresie(aur: 15, lemn: 1)
            ))
        }

        rezultate.append(misiune(
            id: "saptamana-15-\(identificatorSaptamana(data))",
            titlu: "Ritm săptămânal",
            descriere: "Înregistrează 15 completări săptămâna aceasta.",
            progres: completariSaptamana,
            obiectiv: 15,
            recompensa: ResurseProgresie(aur: 25, piatra: 1)
        ))

        let urmatorulPrag = (1...100).map { $0 * 25 }.first { prag in
            raport.completariIstorice >= prag && !esteMisiuneRevendicata("journey-\(prag)")
                || raport.completariIstorice < prag
        } ?? ((raport.completariIstorice / 25 + 1) * 25)
        rezultate.append(misiune(
            id: "journey-\(urmatorulPrag)",
            titlu: "Pas pe cărare",
            descriere: "Înregistrează \(urmatorulPrag) de completări în total.",
            progres: min(raport.completariIstorice, urmatorulPrag),
            obiectiv: urmatorulPrag,
            recompensa: ResurseProgresie(aur: 20, lemn: 1)
        ))

        rezultate.append(misiune(
            id: "streak-7",
            titlu: "O săptămână consecventă",
            descriere: "Completează cel puțin un obicei zilnic timp de șapte zile la rând.",
            progres: raport.streakRecord,
            obiectiv: 7,
            recompensa: ResurseProgresie(aur: 20, cristale: 1)
        ))
        rezultate.append(misiune(
            id: "nivel-5",
            titlu: "Aventurier experimentat",
            descriere: "Ajungi la nivelul 5.",
            progres: raport.nivel,
            obiectiv: 5,
            recompensa: ResurseProgresie(aur: 30, piatra: 1)
        ))
        rezultate.append(misiune(
            id: "cladire-1",
            titlu: "Prima construcție",
            descriere: "Construiește sau îmbunătățește o clădire.",
            progres: niveluriCladiri.values.max() ?? 0,
            obiectiv: 1,
            recompensa: ResurseProgresie(aur: 15, lemn: 1)
        ))
        return rezultate
    }

    private func misiune(
        id: String,
        titlu: String,
        descriere: String,
        progres: Int,
        obiectiv: Int,
        recompensa: ResurseProgresie
    ) -> MisiuneProgresie {
        MisiuneProgresie(
            id: id,
            titlu: titlu,
            descriere: descriere,
            progres: min(max(progres, 0), obiectiv),
            obiectiv: obiectiv,
            recompensa: recompensa,
            esteRevendicata: esteMisiuneRevendicata(id)
        )
    }

    private func esteMisiuneRevendicata(_ id: String) -> Bool {
        starePersistenta.recompenseMisiuni.contains { $0.id == id }
    }

}
