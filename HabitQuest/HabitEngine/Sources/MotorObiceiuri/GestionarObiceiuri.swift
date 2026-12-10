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

        do {
            stare = try depozit.incarca()
            mesajEroare = nil
            poateModificaDatele = true
        } catch {
            stare = StareObiceiuri()
            mesajEroare = "Datele obiceiurilor nu au putut fi citite. Reîncearcă înainte de a continua."
            poateModificaDatele = false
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
        categorie: CategorieObicei? = nil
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
            dificultate: dificultate,
            categorie: categorie,
            obiectiv: obiectiv,
            unitate: unitate,
            frecventa: frecventa,
            dataCrearii: dataCurenta()
        )

        var stareNoua = stare
        stareNoua.obiceiuri.append(obicei)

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
        categorie: CategorieObicei? = nil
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
        stareNoua.completari.removeAll { $0.obiceiID == obiceiID }
        return salveaza(stareNoua, mesaj: "Obiceiul nu a putut fi șters. Încearcă din nou.")
    }

    @discardableResult
    public func seteazaCompletarea(pentru obiceiID: UUID, esteCompletat: Bool) -> Bool {
        guard poateModificaDatele,
              obiceiuriActive.contains(where: { $0.id == obiceiID }) else {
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

    public func progresSaptamanal(pentru obicei: Obicei) -> Int {
        guard case .saptamanala = obicei.frecventa,
              let saptamana = calendar.dateInterval(of: .weekOfYear, for: dataCurenta()) else {
            return 0
        }

        return stare.completari.filter { completare in
            guard completare.obiceiID == obicei.id,
                  let dataCompletarii = completare.zi.data(in: calendar) else {
                return false
            }
            return saptamana.contains(dataCompletarii)
        }.count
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
        try StocareObiceiuriJSON.valideazaCopia(copie)
        try salveaza(copie, mesaj: "Copia nu a putut fi salvată. Încearcă din nou.").get()
    }

    public func reseteazaProgresul() throws {
        guard poateModificaDatele else { throw EroareOperatieObicei.persistentaIndisponibila }
        guard !stare.completari.isEmpty else { return }

        var stareNoua = stare
        stareNoua.completari.removeAll()
        try salveaza(stareNoua, mesaj: "Progresul nu a putut fi resetat. Încearcă din nou.").get()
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
}
