import Foundation
import Observation

public enum EroareOperatieObicei: Error, Equatable {
    case numeGol
    case numePreaLung
    case obiectivInvalid
    case frecventaInvalida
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
            mesajEroare = "Datele obiceiurilor nu au putut fi citite. Reincearca inainte de a continua."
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
        frecventa: FrecventaObicei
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
            mesajEroare = "Obiceiul nu a putut fi salvat. Incearca din nou."
            return .failure(.salvareEsuata)
        }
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
            mesajEroare = "Completarea nu a putut fi salvata. Incearca din nou."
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

    public func curataMesajulDeEroare() {
        mesajEroare = nil
    }

    private func eroareOperatie(pentru eroare: EroareValidareObicei) -> EroareOperatieObicei {
        switch eroare {
        case .numeGol: .numeGol
        case .numePreaLung: .numePreaLung
        case .obiectivInvalid: .obiectivInvalid
        case .frecventaInvalida: .frecventaInvalida
        }
    }
}
