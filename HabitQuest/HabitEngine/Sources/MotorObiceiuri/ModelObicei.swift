import Foundation

public enum TipObicei: String, Codable, Sendable {
    case pozitiv
}

public enum DificultateObicei: String, Codable, CaseIterable, Identifiable, Sendable {
    case usor
    case mediu
    case dificil

    public var id: Self { self }

    public var experienta: Int {
        switch self {
        case .usor: 10
        case .mediu: 20
        case .dificil: 35
        }
    }

    public var titlu: String {
        switch self {
        case .usor: "Ușor"
        case .mediu: "Mediu"
        case .dificil: "Dificil"
        }
    }
}

public enum CategorieObicei: String, Codable, CaseIterable, Identifiable, Sendable {
    case activitateFizica
    case invatare
    case disciplina
    case sanatate
    case creativitate

    public var id: Self { self }

    public var titlu: String {
        switch self {
        case .activitateFizica: "Forță"
        case .invatare: "Înțelepciune"
        case .disciplina: "Disciplină"
        case .sanatate: "Vitalitate"
        case .creativitate: "Creativitate"
        }
    }

    public var simbol: String {
        switch self {
        case .activitateFizica: "figure.run"
        case .invatare: "book.closed"
        case .disciplina: "scope"
        case .sanatate: "heart"
        case .creativitate: "paintpalette"
        }
    }
}

public enum UnitateObiectiv: String, Codable, CaseIterable, Identifiable, Sendable {
    case minute
    case sesiuni

    public var id: Self { self }

    public var titlu: String {
        switch self {
        case .minute: "Minute"
        case .sesiuni: "Sesiuni"
        }
    }

    public func denumire(pentru valoare: Int) -> String {
        switch self {
        case .minute: "minute"
        case .sesiuni: valoare == 1 ? "sesiune" : "sesiuni"
        }
    }

    fileprivate var intervalValid: ClosedRange<Int> {
        switch self {
        case .minute: 1...1440
        case .sesiuni: 1...100
        }
    }
}

public enum FrecventaObicei: Codable, Equatable, Sendable {
    case zilnica
    case saptamanala(sesiuniTinta: Int)
}

public enum EroareValidareObicei: Error, Equatable {
    case numeGol
    case numePreaLung
    case obiectivInvalid
    case frecventaInvalida
}

public struct Obicei: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var nume: String
    public let tip: TipObicei
    public let dificultate: DificultateObicei?
    public var categorie: CategorieObicei?
    public var obiectiv: Int
    public var unitate: UnitateObiectiv
    public var frecventa: FrecventaObicei
    public let dataCrearii: Date
    public var esteActiv: Bool

    public init(
        id: UUID = UUID(),
        nume: String,
        tip: TipObicei = .pozitiv,
        dificultate: DificultateObicei? = .usor,
        categorie: CategorieObicei? = nil,
        obiectiv: Int,
        unitate: UnitateObiectiv,
        frecventa: FrecventaObicei,
        dataCrearii: Date,
        esteActiv: Bool = true
    ) {
        self.id = id
        self.nume = nume
        self.tip = tip
        self.dificultate = dificultate
        self.categorie = categorie
        self.obiectiv = obiectiv
        self.unitate = unitate
        self.frecventa = frecventa
        self.dataCrearii = dataCrearii
        self.esteActiv = esteActiv
    }

    public static func numeCuratat(_ nume: String) -> String {
        nume.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    public static func valideaza(
        nume: String,
        obiectiv: Int?,
        unitate: UnitateObiectiv,
        frecventa: FrecventaObicei
    ) -> EroareValidareObicei? {
        let numeCurat = numeCuratat(nume)
        guard !numeCurat.isEmpty else { return .numeGol }
        guard numeCurat.count <= 60 else { return .numePreaLung }
        guard let obiectiv, unitate.intervalValid.contains(obiectiv) else {
            return .obiectivInvalid
        }

        if case let .saptamanala(sesiuniTinta) = frecventa,
           !(1...7).contains(sesiuniTinta) {
            return .frecventaInvalida
        }

        return nil
    }
}

public struct ZiCalendaristica: Codable, Hashable, Identifiable, Sendable {
    public let era: Int
    public let an: Int
    public let luna: Int
    public let zi: Int

    public var id: String { "\(era)-\(an)-\(luna)-\(zi)" }

    public init(data: Date, calendar: Calendar) {
        let componente = calendar.dateComponents([.era, .year, .month, .day], from: data)
        era = componente.era ?? 1
        an = componente.year ?? 0
        luna = componente.month ?? 0
        zi = componente.day ?? 0
    }

    public func data(in calendar: Calendar) -> Date? {
        var componente = DateComponents()
        componente.calendar = calendar
        componente.timeZone = calendar.timeZone
        componente.era = era
        componente.year = an
        componente.month = luna
        componente.day = zi
        return calendar.date(from: componente)
    }
}

public struct CompletareObicei: Codable, Equatable, Identifiable, Sendable {
    public let obiceiID: UUID
    public let zi: ZiCalendaristica

    public var id: String { "\(obiceiID.uuidString)-\(zi.id)" }

    public init(obiceiID: UUID, zi: ZiCalendaristica) {
        self.obiceiID = obiceiID
        self.zi = zi
    }
}

public struct StareObiceiuri: Codable, Equatable, Sendable {
    public var obiceiuri: [Obicei]
    public var completari: [CompletareObicei]

    public init(obiceiuri: [Obicei] = [], completari: [CompletareObicei] = []) {
        self.obiceiuri = obiceiuri
        self.completari = completari
    }
}
