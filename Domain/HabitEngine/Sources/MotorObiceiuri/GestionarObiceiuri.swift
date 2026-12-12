import Foundation
import Observation

public enum EroareOperatieObicei: Error, Equatable {
    case numeGol
    case numePreaLung
    case obiectivInvalid
    case frecventaInvalida
    case obiceiInexistent
    case persistentaIndisponibila
    case salvareEsuata
}

@MainActor
@Observable
public final class GestionarObiceiuri {
    private static let orizontReconciliereZile = 150

    public private(set) var stare: StareObiceiuri
    public private(set) var mesajEroare: String?
    public private(set) var poateModificaDatele: Bool

    @ObservationIgnored private let depozit: any DepozitObiceiuri
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let dataCurenta: () -> Date

    public var obiceiuriActive: [Obicei] {
        stare.obiceiuri.filter(\.esteActiv)
    }

    public var obiceiuriArhivate: [Obicei] {
        stare.obiceiuri.filter { !$0.esteActiv }
    }

    public init(
        depozit: any DepozitObiceiuri = StocareObiceiuriJSON(),
        calendar: Calendar = .autoupdatingCurrent,
        dataCurenta: @escaping () -> Date = { Date() }
    ) {
        self.depozit = depozit
        self.calendar = calendar
        self.dataCurenta = dataCurenta

        guard let stareIncarcata = try? depozit.incarca() else {
            stare = StareObiceiuri()
            mesajEroare = "Datele obiceiurilor nu au putut fi citite. Reîncearcă înainte de a continua."
            poateModificaDatele = false
            return
        }

        var starePregatita = stareIncarcata
        let aMigratIstoricul = Self.migreazaIstoricul(&starePregatita)
        let aCreatPozitii = Self.asiguraPozitiiCladiri(&starePregatita)
        let acum = dataCurenta()
        let aReconstruitZilele = Self.reconciliazaZileLipsa(&starePregatita, calendar: calendar, acum: acum)
        let aFinalizatTrecutul = Self.finalizeazaTrecutul(&starePregatita, calendar: calendar, acum: acum)
        let aEvaluatSaptamanile = Self.evalueazaTinteSaptamanale(&starePregatita, calendar: calendar, acum: acum)
        let ziAstazi = ZiCalendaristica(data: acum, calendar: calendar)
        let aCreatSnapshotAzi = Self.asiguraInstantaneuPentruZi(ziAstazi, in: &starePregatita)
        stare = starePregatita
        if aMigratIstoricul || aCreatPozitii || aReconstruitZilele || aFinalizatTrecutul || aEvaluatSaptamanile || aCreatSnapshotAzi {
            do {
                try depozit.salveaza(starePregatita)
                mesajEroare = nil
                poateModificaDatele = true
            } catch {
                mesajEroare = "Istoricul pregătit nu a putut fi salvat. Reîncearcă înainte de a continua."
                poateModificaDatele = false
            }
        } else {
            mesajEroare = nil
            poateModificaDatele = true
        }
    }

    @discardableResult
    public func reincearcaIncarcarea() -> Bool {
        do {
            stare = try depozit.incarca()
            mesajEroare = nil
            poateModificaDatele = true
            return true
        } catch {
            mesajEroare = "Datele obiceiurilor nu au putut fi citite."
            poateModificaDatele = false
            return false
        }
    }

    public func creeazaObicei(
        nume: String,
        obiectiv: Int?,
        unitate: UnitateObiectiv,
        frecventa: FrecventaObicei,
        dificultate: DificultateObicei = .usor,
        categorie: CategorieObicei? = nil,
        tip: TipObicei = .pozitiv
    ) -> Result<UUID, EroareOperatieObicei> {
        if let eroare = Obicei.valideaza(
            nume: nume,
            obiectiv: obiectiv,
            unitate: unitate,
            frecventa: frecventa
        ) {
            return .failure(eroareOperatie(pentru: eroare))
        }

        guard poateModificaDatele, let obiectiv else {
            return .failure(.persistentaIndisponibila)
        }

        let obicei = Obicei(
            nume: Obicei.numeCuratat(nume),
            tip: tip,
            dificultate: dificultate,
            categorie: categorie,
            obiectiv: obiectiv,
            unitate: unitate,
            frecventa: frecventa,
            dataCrearii: dataCurenta()
        )

        var stareNoua = stare
        stareNoua.obiceiuri.append(obicei)
        if tip == .pozitiv {
            Self.adaugaPozitieCladire(pentru: obicei, in: &stareNoua)
        }
        actualizeazaInstantaneuPentruZi(ZiCalendaristica(data: dataCurenta(), calendar: calendar), in: &stareNoua)

        do {
            try depozit.salveaza(stareNoua)
            stare = stareNoua
            mesajEroare = nil
            return .success(obicei.id)
        } catch {
            mesajEroare = "Obiceiul nu a putut fi salvat. Încearcă din nou."
            return .failure(.salvareEsuata)
        }
    }

    @discardableResult
    public func editeazaObicei(
        _ obiceiID: UUID,
        nume: String,
        obiectiv: Int?,
        unitate: UnitateObiectiv,
        frecventa: FrecventaObicei,
        categorie: CategorieObicei? = nil,
        tip: TipObicei? = nil
    ) -> Result<Void, EroareOperatieObicei> {
        if let eroare = Obicei.valideaza(
            nume: nume,
            obiectiv: obiectiv,
            unitate: unitate,
            frecventa: frecventa
        ) {
            return .failure(eroareOperatie(pentru: eroare))
        }

        guard poateModificaDatele, let obiectiv else {
            return .failure(.persistentaIndisponibila)
        }

        var stareNoua = stare
        guard let index = stareNoua.obiceiuri.firstIndex(where: { $0.id == obiceiID }) else {
            return .failure(.obiceiInexistent)
        }

        stareNoua.obiceiuri[index].nume = Obicei.numeCuratat(nume)
        stareNoua.obiceiuri[index].obiectiv = obiectiv
        stareNoua.obiceiuri[index].unitate = unitate
        stareNoua.obiceiuri[index].frecventa = frecventa
        stareNoua.obiceiuri[index].categorie = categorie
        if let tip { stareNoua.obiceiuri[index].tip = tip }
        if stareNoua.obiceiuri[index].tip == .pozitiv,
           !stareNoua.pozitiiCladiri.contains(where: { $0.obiceiID == obiceiID }) {
            Self.adaugaPozitieCladire(pentru: stareNoua.obiceiuri[index], in: &stareNoua)
        }
        actualizeazaInstantaneuPentruZi(ZiCalendaristica(data: dataCurenta(), calendar: calendar), in: &stareNoua)

        return salveaza(stareNoua, mesaj: "Obiceiul nu a putut fi salvat. Încearcă din nou.")
    }

    @discardableResult
    public func seteazaActivitatea(
        _ esteActiv: Bool,
        pentru obiceiID: UUID
    ) -> Result<Void, EroareOperatieObicei> {
        guard poateModificaDatele else {
            return .failure(.persistentaIndisponibila)
        }

        var stareNoua = stare
        guard let index = stareNoua.obiceiuri.firstIndex(where: { $0.id == obiceiID }) else {
            return .failure(.obiceiInexistent)
        }

        guard stareNoua.obiceiuri[index].esteActiv != esteActiv else {
            return .success(())
        }

        stareNoua.obiceiuri[index].esteActiv = esteActiv
        let zi = ZiCalendaristica(data: dataCurenta(), calendar: calendar)
        if esteActiv {
            actualizeazaInstantaneuPentruZi(zi, in: &stareNoua)
        } else if let indexZi = stareNoua.instantaneeZilnice.firstIndex(where: { $0.zi == zi }),
                  let indexIntrare = stareNoua.instantaneeZilnice[indexZi].intrari.firstIndex(where: { $0.obiceiID == obiceiID }),
                  stareNoua.instantaneeZilnice[indexZi].intrari[indexIntrare].rezultat == .inAsteptare {
            stareNoua.instantaneeZilnice[indexZi].intrari[indexIntrare].rezultat = .pauza
        }
        return salveaza(
            stareNoua,
            mesaj: "Starea obiceiului nu a putut fi salvată. Încearcă din nou."
        )
    }

    @discardableResult
    public func stergeObicei(
        _ obiceiID: UUID
    ) -> Result<Void, EroareOperatieObicei> {
        guard poateModificaDatele else {
            return .failure(.persistentaIndisponibila)
        }

        var stareNoua = stare
        guard stareNoua.obiceiuri.contains(where: { $0.id == obiceiID }) else {
            return .failure(.obiceiInexistent)
        }

        stareNoua.obiceiuri.removeAll { $0.id == obiceiID }
        let ziAstazi = ZiCalendaristica(data: dataCurenta(), calendar: calendar)
        if let indexZi = stareNoua.instantaneeZilnice.firstIndex(where: { $0.zi == ziAstazi }),
           let indexIntrare = stareNoua.instantaneeZilnice[indexZi].intrari.firstIndex(where: { $0.obiceiID == obiceiID }),
           stareNoua.instantaneeZilnice[indexZi].intrari[indexIntrare].rezultat == .inAsteptare {
            stareNoua.instantaneeZilnice[indexZi].intrari[indexIntrare].rezultat = .pauza
        }
        stareNoua.pozitiiCladiri.removeAll { $0.obiceiID == obiceiID }
        return salveaza(stareNoua, mesaj: "Obiceiul nu a putut fi șters. Încearcă din nou.")
    }

    @discardableResult
    public func seteazaCompletarea(pentru obiceiID: UUID, esteCompletat: Bool) -> Bool {
        guard poateModificaDatele,
              obiceiuriActive.contains(where: { $0.id == obiceiID && $0.tip == .pozitiv }) else {
            return false
        }

        let zi = ZiCalendaristica(data: dataCurenta(), calendar: calendar)
        var stareNoua = stare

        let index = stareNoua.completari.firstIndex(where: {
            $0.obiceiID == obiceiID && $0.zi == zi
        })

        if esteCompletat, index == nil {
            stareNoua.completari.append(CompletareObicei(obiceiID: obiceiID, zi: zi))
        } else if !esteCompletat, let index {
            stareNoua.completari.remove(at: index)
        } else {
            return true
        }

        actualizeazaInstantaneuPentruZi(zi, in: &stareNoua)
        guard let obicei = stare.obiceiuri.first(where: { $0.id == obiceiID }) else { return false }
        let progresAnterior = MotorProgresObicei.calculeaza(
            pentru: obicei,
            in: stare,
            la: dataCurenta(),
            calendar: calendar
        ).progresCurent
        let progresNou = MotorProgresObicei.calculeaza(
            pentru: obicei,
            in: stareNoua,
            la: dataCurenta(),
            calendar: calendar
        ).progresCurent
        actualizeazaEvenimentePrag(
            pentru: obiceiID,
            progresAnterior: progresAnterior,
            progresNou: progresNou,
            zi: zi,
            in: &stareNoua
        )

        do {
            try depozit.salveaza(stareNoua)
            stare = stareNoua
            mesajEroare = nil
            return true
        } catch {
            mesajEroare = "Completarea nu a putut fi salvată. Încearcă din nou."
            return false
        }
    }

    public func esteCompletatAstazi(_ obiceiID: UUID) -> Bool {
        let zi = ZiCalendaristica(data: dataCurenta(), calendar: calendar)
        return stare.completari.contains {
            $0.obiceiID == obiceiID && $0.zi == zi
        }
    }

    public func rezultatAstazi(pentru obiceiID: UUID) -> RezultatObiceiZi {
        let zi = ZiCalendaristica(data: dataCurenta(), calendar: calendar)
        return stare.instantaneeZilnice.first(where: { $0.zi == zi })?
            .intrari.first(where: { $0.obiceiID == obiceiID })?.rezultat ?? .inAsteptare
    }

    @discardableResult
    public func marcheazaRezultat(_ rezultat: RezultatObiceiZi, pentru obiceiID: UUID) -> Bool {
        guard poateModificaDatele,
              let obicei = obiceiuriActive.first(where: { $0.id == obiceiID }),
              obicei.tip == .negativ,
              [.inAsteptare, .evitat, .abatere].contains(rezultat) else {
            return false
        }

        let zi = ZiCalendaristica(data: dataCurenta(), calendar: calendar)
        var stareNoua = stare
        actualizeazaInstantaneuPentruZi(zi, in: &stareNoua)
        guard let indexZi = stareNoua.instantaneeZilnice.firstIndex(where: { $0.zi == zi }),
              let indexObicei = stareNoua.instantaneeZilnice[indexZi].intrari.firstIndex(where: { $0.obiceiID == obiceiID }) else {
            return false
        }

        stareNoua.instantaneeZilnice[indexZi].intrari[indexObicei].rezultat = rezultat
        stareNoua.instantaneeZilnice[indexZi].evenimenteRPG.removeAll {
            $0.obiceiID == obiceiID && ($0.tip == .lovituraBoss || $0.tip == .regenerareBoss)
        }
        if rezultat == .evitat || rezultat == .abatere {
            let tipEveniment: TipEvenimentRPG = rezultat == .evitat ? .lovituraBoss : .regenerareBoss
            let valoare = rezultat == .evitat ? 10 : 5
            stareNoua.instantaneeZilnice[indexZi].evenimenteRPG.append(
                EvenimentRPGInstantaneu(
                    id: "boss-\(obiceiID.uuidString)-\(zi.id)",
                    obiceiID: obiceiID,
                    tip: tipEveniment,
                    valoare: valoare
                )
            )
        }

        let progresAnterior = MotorProgresObicei.calculeaza(
            pentru: obicei,
            in: stare,
            la: dataCurenta(),
            calendar: calendar
        ).progresCurent
        let progresNou = MotorProgresObicei.calculeaza(
            pentru: obicei,
            in: stareNoua,
            la: dataCurenta(),
            calendar: calendar
        ).progresCurent
        actualizeazaEvenimentePrag(
            pentru: obiceiID,
            progresAnterior: progresAnterior,
            progresNou: progresNou,
            zi: zi,
            in: &stareNoua
        )

        if case .success = salveaza(stareNoua, mesaj: "Rezultatul zilei nu a putut fi salvat. Încearcă din nou.") {
            return true
        }
        return false
    }

    public func instantaneu(pentru zi: ZiCalendaristica) -> InstantaneuZi? {
        stare.instantaneeZilnice.first { $0.zi == zi }
    }

    public func instantaneu(pentru zi: Date) -> InstantaneuZi? {
        instantaneu(pentru: ZiCalendaristica(data: zi, calendar: calendar))
    }

    public func pozitieCladire(pentru obiceiID: UUID) -> CGPoint {
        guard let pozitie = stare.pozitiiCladiri.first(where: { $0.obiceiID == obiceiID }) else {
            return CGPoint(x: 0.5, y: 0.5)
        }
        return CGPoint(x: pozitie.x, y: pozitie.y)
    }

    public func progres(pentru obiceiID: UUID) -> ProgresObicei? {
        guard let obicei = stare.obiceiuri.first(where: { $0.id == obiceiID }) else { return nil }
        return MotorProgresObicei.calculeaza(pentru: obicei, in: stare, la: dataCurenta(), calendar: calendar)
    }

    public func boss(pentru obiceiID: UUID) -> StareBossObicei? {
        guard let obicei = stare.obiceiuri.first(where: { $0.id == obiceiID && $0.tip == .negativ }) else { return nil }
        return MotorProgresObicei.boss(pentru: obicei, in: stare, la: dataCurenta(), calendar: calendar)
    }

    public func progresSaptamanal(pentru obicei: Obicei) -> Int {
        progresSaptamanal(pentru: obicei, la: dataCurenta())
    }

    public func progresSaptamanal(pentru obicei: Obicei, la data: Date) -> Int {
        guard case .saptamanala = obicei.frecventa,
              let saptamana = calendar.dateInterval(of: .weekOfYear, for: data) else {
            return 0
        }

        switch obicei.tip {
        case .pozitiv:
            return stare.completari.filter { completare in
                guard completare.obiceiID == obicei.id,
                      let dataCompletarii = completare.zi.data(in: calendar) else { return false }
                return saptamana.contains(dataCompletarii)
            }.count
        case .negativ:
            return stare.instantaneeZilnice.filter { instantaneu in
                guard let dataInstantaneului = instantaneu.zi.data(in: calendar),
                      saptamana.contains(dataInstantaneului) else { return false }
                return instantaneu.intrari.contains {
                    $0.obiceiID == obicei.id && $0.rezultat == .evitat
                }
            }.count
        }
    }

    private func actualizeazaEvenimentePrag(
        pentru obiceiID: UUID,
        progresAnterior: Int,
        progresNou: Int,
        zi: ZiCalendaristica,
        in stare: inout StareObiceiuri
    ) {
        guard let indexZi = stare.instantaneeZilnice.firstIndex(where: { $0.zi == zi }) else { return }
        if progresNou < progresAnterior {
            stare.instantaneeZilnice[indexZi].evenimenteRPG.removeAll { eveniment in
                guard eveniment.obiceiID == obiceiID, eveniment.tip == .pragAtins else { return false }
                let prag = Int(eveniment.id.split(separator: "-").last ?? "") ?? Int.max
                return prag > progresNou
            }
        }
        guard progresNou > progresAnterior else { return }
        let existente = Set(stare.instantaneeZilnice.flatMap(\.evenimenteRPG).map(\.id))
        for prag in MotorProgresObicei.praguri where prag > progresAnterior && prag <= progresNou {
            let idEveniment = "prag-\(obiceiID.uuidString)-\(prag)"
            guard !existente.contains(idEveniment) else { continue }
            stare.instantaneeZilnice[indexZi].evenimenteRPG.append(
                EvenimentRPGInstantaneu(
                    id: idEveniment,
                    obiceiID: obiceiID,
                    tip: .pragAtins,
                    valoare: 15 + (MotorProgresObicei.praguri.firstIndex(of: prag) ?? 0) * 5
                )
            )
        }
    }

    public func completari(pentru obiceiID: UUID) -> [CompletareObicei] {
        stare.completari
            .filter { $0.obiceiID == obiceiID }
            .sorted { prima, aDoua in
                let primaData = prima.zi.data(in: calendar)
                let aDouaData = aDoua.zi.data(in: calendar)

                if let primaData, let aDouaData, primaData != aDouaData {
                    return primaData > aDouaData
                }
                return prima.id > aDoua.id
            }
    }

    public func curataMesajulDeEroare() {
        mesajEroare = nil
    }

    public func exportaCopia() throws -> Data {
        guard poateModificaDatele else { throw EroareOperatieObicei.persistentaIndisponibila }
        return try StocareObiceiuriJSON.codifica(stare)
    }

    public func importaCopia(_ copie: StareObiceiuri) throws {
        guard poateModificaDatele else { throw EroareOperatieObicei.persistentaIndisponibila }
        var starePregatita = copie
        _ = Self.migreazaIstoricul(&starePregatita)
        _ = Self.asiguraPozitiiCladiri(&starePregatita)
        let ziAstazi = ZiCalendaristica(data: dataCurenta(), calendar: calendar)
        if starePregatita.instantaneeZilnice.contains(where: { $0.zi == ziAstazi }) {
            actualizeazaInstantaneuPentruZi(ziAstazi, in: &starePregatita)
        }
        try StocareObiceiuriJSON.valideazaCopia(starePregatita)
        try salveaza(starePregatita, mesaj: "Copia nu a putut fi salvată. Încearcă din nou.").get()
    }

    public func reseteazaProgresul() throws {
        guard poateModificaDatele else { throw EroareOperatieObicei.persistentaIndisponibila }
        guard !stare.completari.isEmpty || !stare.instantaneeZilnice.isEmpty else { return }

        var stareNoua = stare
        stareNoua.completari.removeAll()
        stareNoua.instantaneeZilnice.removeAll()
        try salveaza(stareNoua, mesaj: "Progresul nu a putut fi resetat. Încearcă din nou.").get()
    }

    public func finalizeazaZi(_ data: Date) {
        guard poateModificaDatele else { return }
        let zi = ZiCalendaristica(data: data, calendar: calendar)
        var stareNoua = stare
        guard Self.finalizeaza(&stareNoua, zi: zi) else { return }
        _ = salveaza(stareNoua, mesaj: "Ziua nu a putut fi închisă în istoric.")
    }

    public func finalizeazaZileAnterioare(panaLa data: Date) {
        guard poateModificaDatele else { return }
        var stareNoua = stare
        let aFinalizatZile = Self.finalizeazaTrecutul(&stareNoua, calendar: calendar, acum: data)
        let aEvaluatSaptamanile = Self.evalueazaTinteSaptamanale(&stareNoua, calendar: calendar, acum: data)
        guard aFinalizatZile || aEvaluatSaptamanile else { return }
        _ = salveaza(stareNoua, mesaj: "Zilele încheiate nu au putut fi salvate în istoric.")
    }

    private func eroareOperatie(pentru eroare: EroareValidareObicei) -> EroareOperatieObicei {
        switch eroare {
        case .numeGol: .numeGol
        case .numePreaLung: .numePreaLung
        case .obiectivInvalid: .obiectivInvalid
        case .frecventaInvalida: .frecventaInvalida
        }
    }

    private func salveaza(
        _ stareNoua: StareObiceiuri,
        mesaj: String
    ) -> Result<Void, EroareOperatieObicei> {
        do {
            try depozit.salveaza(stareNoua)
            stare = stareNoua
            mesajEroare = nil
            return .success(())
        } catch {
            mesajEroare = mesaj
            return .failure(.salvareEsuata)
        }
    }

    private func actualizeazaInstantaneuPentruZi(_ zi: ZiCalendaristica, in stare: inout StareObiceiuri) {
        let completari = Set(stare.completari.filter { $0.zi == zi }.map(\.obiceiID))
        let instantaneuAnterior = stare.instantaneeZilnice.first(where: { $0.zi == zi })
        let intrariAnterioare = Dictionary(
            uniqueKeysWithValues: instantaneuAnterior?.intrari.map { ($0.obiceiID, $0) } ?? []
        )
        let iduriActive = Set(stare.obiceiuri.filter(\.esteActiv).map(\.id))
        var intrari = stare.obiceiuri.filter(\.esteActiv).map { obicei in
            let anterior = intrariAnterioare[obicei.id]
            let rezultat: RezultatObiceiZi
            if completari.contains(obicei.id) {
                rezultat = .completat
            } else if obicei.tip == .negativ {
                if let rezultatAnterior = anterior?.rezultat, rezultatAnterior == .evitat || rezultatAnterior == .abatere {
                    rezultat = rezultatAnterior
                } else {
                    rezultat = .inAsteptare
                }
            } else {
                rezultat = .inAsteptare
            }
            let pastreazaContextul = anterior?.rezultat != nil && anterior?.rezultat != .inAsteptare && rezultat != .inAsteptare
            return IntrareInstantaneuZi(
                obiceiID: obicei.id,
                nume: pastreazaContextul ? anterior?.nume ?? obicei.nume : obicei.nume,
                tip: pastreazaContextul ? anterior?.tip ?? obicei.tip : obicei.tip,
                obiectiv: pastreazaContextul ? anterior?.obiectiv ?? obicei.obiectiv : obicei.obiectiv,
                unitate: pastreazaContextul ? anterior?.unitate ?? obicei.unitate : obicei.unitate,
                frecventa: pastreazaContextul ? anterior?.frecventa ?? obicei.frecventa : obicei.frecventa,
                categorie: pastreazaContextul ? anterior?.categorie ?? obicei.categorie : obicei.categorie,
                rezultat: rezultat,
                rezultatSaptamanal: anterior?.rezultatSaptamanal
            )
        }
        intrari.append(contentsOf: (instantaneuAnterior?.intrari ?? []).filter { !iduriActive.contains($0.obiceiID) })
        intrari.sort { $0.obiceiID.uuidString < $1.obiceiID.uuidString }

        if let index = stare.instantaneeZilnice.firstIndex(where: { $0.zi == zi }) {
            let evenimente = stare.instantaneeZilnice[index].evenimenteRPG
            stare.instantaneeZilnice[index].intrari = intrari
            stare.instantaneeZilnice[index].evenimenteRPG = evenimente
        } else {
            stare.instantaneeZilnice.append(InstantaneuZi(zi: zi, intrari: intrari))
        }
    }

    private static func reconciliazaZileLipsa(
        _ stare: inout StareObiceiuri,
        calendar: Calendar,
        acum: Date
    ) -> Bool {
        let azi = calendar.startOfDay(for: acum)
        guard let reper = stare.instantaneeZilnice.compactMap({ instantaneu -> (Date, InstantaneuZi)? in
            guard let data = instantaneu.zi.data(in: calendar),
                  calendar.startOfDay(for: data) < azi,
                  !instantaneu.intrari.isEmpty,
                  instantaneu.intrari.allSatisfy({
                      $0.nume != nil && $0.tip != nil && $0.obiectiv != nil && $0.unitate != nil && $0.frecventa != nil
                  }) else { return nil }
            return (calendar.startOfDay(for: data), instantaneu)
        }).max(by: { $0.0 < $1.0 }) else {
            return false
        }

        var schimbata = false
        let dupaReper = calendar.date(byAdding: .day, value: 1, to: reper.0) ?? azi
        let limita = calendar.date(byAdding: .day, value: -orizontReconciliereZile, to: azi) ?? azi
        var cursor = max(dupaReper, limita)
        while cursor < azi {
            let zi = ZiCalendaristica(data: cursor, calendar: calendar)
            if !stare.instantaneeZilnice.contains(where: { $0.zi == zi }) {
                var intrari = reper.1.intrari.map { intrare -> IntrareInstantaneuZi in
                    var intrareNoua = intrare
                    intrareNoua.rezultat = .inAsteptare
                    intrareNoua.rezultatSaptamanal = nil
                    if let obicei = stare.obiceiuri.first(where: { $0.id == intrare.obiceiID }), !obicei.esteActiv {
                        intrareNoua.rezultat = .pauza
                    } else if !stare.obiceiuri.contains(where: { $0.id == intrare.obiceiID }) {
                        intrareNoua.rezultat = .necunoscut
                    }
                    return intrareNoua
                }
                let iduriIncluse = Set(intrari.map(\.obiceiID))
                for obicei in stare.obiceiuri where obicei.esteActiv && !iduriIncluse.contains(obicei.id) {
                    guard calendar.startOfDay(for: obicei.dataCrearii) <= cursor else { continue }
                    intrari.append(
                        IntrareInstantaneuZi(
                            obiceiID: obicei.id,
                            nume: obicei.nume,
                            tip: obicei.tip,
                            obiectiv: obicei.obiectiv,
                            unitate: obicei.unitate,
                            frecventa: obicei.frecventa,
                            categorie: obicei.categorie,
                            rezultat: .inAsteptare
                        )
                    )
                }
                intrari.sort { $0.obiceiID.uuidString < $1.obiceiID.uuidString }
                stare.instantaneeZilnice.append(InstantaneuZi(zi: zi, intrari: intrari))
                schimbata = true
            }
            guard let urmatoarea = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = urmatoarea
        }
        return schimbata
    }

    private static func asiguraInstantaneuPentruZi(_ zi: ZiCalendaristica, in stare: inout StareObiceiuri) -> Bool {
        let active = stare.obiceiuri.filter(\.esteActiv)
        guard !active.isEmpty else { return false }
        if let index = stare.instantaneeZilnice.firstIndex(where: { $0.zi == zi }) {
            var schimbata = false
            for obicei in active {
                guard let pozitie = stare.instantaneeZilnice[index].intrari.firstIndex(where: { $0.obiceiID == obicei.id }) else {
                    stare.instantaneeZilnice[index].intrari.append(
                        IntrareInstantaneuZi(
                            obiceiID: obicei.id,
                            nume: obicei.nume,
                            tip: obicei.tip,
                            obiectiv: obicei.obiectiv,
                            unitate: obicei.unitate,
                            frecventa: obicei.frecventa,
                            categorie: obicei.categorie,
                            rezultat: .inAsteptare
                        )
                    )
                    schimbata = true
                    continue
                }
                if stare.instantaneeZilnice[index].intrari[pozitie].nume == nil {
                    stare.instantaneeZilnice[index].intrari[pozitie].nume = obicei.nume
                    stare.instantaneeZilnice[index].intrari[pozitie].tip = obicei.tip
                    stare.instantaneeZilnice[index].intrari[pozitie].obiectiv = obicei.obiectiv
                    stare.instantaneeZilnice[index].intrari[pozitie].unitate = obicei.unitate
                    stare.instantaneeZilnice[index].intrari[pozitie].frecventa = obicei.frecventa
                    schimbata = true
                }
            }
            return schimbata
        }

        var intrari = active.map { obicei in
            IntrareInstantaneuZi(
                obiceiID: obicei.id,
                nume: obicei.nume,
                tip: obicei.tip,
                obiectiv: obicei.obiectiv,
                unitate: obicei.unitate,
                frecventa: obicei.frecventa,
                categorie: obicei.categorie,
                rezultat: .inAsteptare
            )
        }
        intrari.sort { $0.obiceiID.uuidString < $1.obiceiID.uuidString }
        stare.instantaneeZilnice.append(InstantaneuZi(zi: zi, intrari: intrari))
        return true
    }

    private static func migreazaIstoricul(_ stare: inout StareObiceiuri) -> Bool {
        var schimbata = false
        let completariPerZi = Dictionary(grouping: stare.completari, by: \.zi)
        for (zi, completari) in completariPerZi {
            let index: Int
            if let existent = stare.instantaneeZilnice.firstIndex(where: { $0.zi == zi }) {
                index = existent
            } else {
                stare.instantaneeZilnice.append(InstantaneuZi(zi: zi))
                index = stare.instantaneeZilnice.count - 1
                schimbata = true
            }

            for completare in completari where !stare.instantaneeZilnice[index].intrari.contains(where: { $0.obiceiID == completare.obiceiID }) {
                stare.instantaneeZilnice[index].intrari.append(
                    IntrareInstantaneuZi(obiceiID: completare.obiceiID, rezultat: .completat)
                )
                schimbata = true
            }
        }
        return schimbata
    }

    private static func asiguraPozitiiCladiri(_ stare: inout StareObiceiuri) -> Bool {
        let existente = Set(stare.pozitiiCladiri.map(\.obiceiID))
        let obiceiuri = stare.obiceiuri.filter { $0.tip == .pozitiv && !existente.contains($0.id) }
            .sorted { $0.id.uuidString < $1.id.uuidString }
        guard !obiceiuri.isEmpty else { return false }
        for obicei in obiceiuri {
            adaugaPozitieCladire(pentru: obicei, in: &stare)
        }
        return true
    }

    private static func adaugaPozitieCladire(pentru obicei: Obicei, in stare: inout StareObiceiuri) {
        guard !stare.pozitiiCladiri.contains(where: { $0.obiceiID == obicei.id }) else { return }
        let locuri = [
            CGPoint(x: 0.28, y: 0.30), CGPoint(x: 0.66, y: 0.28),
            CGPoint(x: 0.76, y: 0.57), CGPoint(x: 0.45, y: 0.68),
            CGPoint(x: 0.23, y: 0.58), CGPoint(x: 0.50, y: 0.43)
        ]
        var index = 0
        var pozitie: CGPoint
        while true {
            if index < locuri.count {
                pozitie = locuri[index]
            } else {
                let extra = index - locuri.count
                let unghi = Double(extra) * 2.399963229728653
                let raza = min(0.32, 0.13 + sqrt(Double(extra + 1)) * 0.055)
                pozitie = CGPoint(x: 0.5 + cos(unghi) * raza, y: 0.5 + sin(unghi) * raza * 0.62)
            }
            let ocupata = stare.pozitiiCladiri.contains {
                abs($0.x - pozitie.x) < 0.001 && abs($0.y - pozitie.y) < 0.001
            }
            if !ocupata { break }
            index += 1
        }
        stare.pozitiiCladiri.append(
            PozitieCladireObicei(
                obiceiID: obicei.id,
                x: pozitie.x,
                y: pozitie.y,
                tipCladire: .recomandat(pentru: obicei.categorie)
            )
        )
    }

    private static func finalizeazaTrecutul(_ stare: inout StareObiceiuri, calendar: Calendar, acum: Date) -> Bool {
        let azi = calendar.startOfDay(for: acum)
        let zileNefinalizate = stare.instantaneeZilnice.compactMap { instantaneu -> ZiCalendaristica? in
            guard !instantaneu.esteFinalizat,
                  let data = instantaneu.zi.data(in: calendar),
                  calendar.startOfDay(for: data) < azi else { return nil }
            return instantaneu.zi
        }
        var schimbata = false
        for zi in zileNefinalizate {
            if finalizeaza(&stare, zi: zi) { schimbata = true }
        }
        return schimbata
    }

    private static func evalueazaTinteSaptamanale(
        _ stare: inout StareObiceiuri,
        calendar: Calendar,
        acum: Date
    ) -> Bool {
        guard let saptamanaCurenta = calendar.dateInterval(of: .weekOfYear, for: acum) else { return false }
        let grupuri = Dictionary(grouping: stare.instantaneeZilnice.indices) { index in
            let instantaneu = stare.instantaneeZilnice[index]
            let data = instantaneu.zi.data(in: calendar) ?? .distantPast
            return calendar.dateInterval(of: .weekOfYear, for: data)?.start ?? data
        }
        var schimbata = false

        for (inceputSaptamana, indecsi) in grupuri where inceputSaptamana < saptamanaCurenta.start {
            let indecsiSortati = indecsi.sorted {
                (stare.instantaneeZilnice[$0].zi.data(in: calendar) ?? .distantPast)
                    < (stare.instantaneeZilnice[$1].zi.data(in: calendar) ?? .distantPast)
            }
            var ultimaIntrare: [UUID: (instantaneu: Int, intrare: Int, tinta: Int)] = [:]
            var evaluateDeja = Set<UUID>()
            for indexInstantaneu in indecsiSortati {
                for indexIntrare in stare.instantaneeZilnice[indexInstantaneu].intrari.indices {
                    let intrare = stare.instantaneeZilnice[indexInstantaneu].intrari[indexIntrare]
                    guard intrare.tip == .pozitiv,
                          case let .saptamanala(tinta)? = intrare.frecventa else { continue }
                    if intrare.rezultatSaptamanal != nil {
                        evaluateDeja.insert(intrare.obiceiID)
                        continue
                    }
                    ultimaIntrare[intrare.obiceiID] = (indexInstantaneu, indexIntrare, tinta)
                }
            }
            evaluateDeja.forEach { ultimaIntrare.removeValue(forKey: $0) }

            for (obiceiID, pozitie) in ultimaIntrare {
                let completariInSaptamana = stare.completari.filter { completare in
                    guard completare.obiceiID == obiceiID,
                          let data = completare.zi.data(in: calendar) else { return false }
                    return calendar.dateInterval(of: .weekOfYear, for: data)?.start == inceputSaptamana
                }.count
                stare.instantaneeZilnice[pozitie.instantaneu].intrari[pozitie.intrare].rezultatSaptamanal =
                    completariInSaptamana >= pozitie.tinta ? .completat : .ratat
                schimbata = true
            }
        }
        return schimbata
    }

    private static func finalizeaza(_ stare: inout StareObiceiuri, zi: ZiCalendaristica) -> Bool {
        guard let index = stare.instantaneeZilnice.firstIndex(where: { $0.zi == zi }),
              !stare.instantaneeZilnice[index].esteFinalizat else { return false }
        for intrare in stare.instantaneeZilnice[index].intrari.indices where stare.instantaneeZilnice[index].intrari[intrare].rezultat == .inAsteptare {
            let element = stare.instantaneeZilnice[index].intrari[intrare]
            if element.tip == .pozitiv,
               case .zilnica? = element.frecventa {
                stare.instantaneeZilnice[index].intrari[intrare].rezultat = .ratat
            } else {
                stare.instantaneeZilnice[index].intrari[intrare].rezultat = .necunoscut
            }
        }
        stare.instantaneeZilnice[index].esteFinalizat = true
        return true
    }
}
