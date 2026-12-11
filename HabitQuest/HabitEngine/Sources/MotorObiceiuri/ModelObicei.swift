import Foundation

public enum TipObicei: String, Codable, Sendable {
    case pozitiv
    case negativ
}

public enum DificultateObicei: String, Codable, CaseIterable, Identifiable, Sendable {
    case usor
    case mediu
    case dificil

    public var id: Self { self }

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

    public var familieCosmetica: FamilieCosmetica {
        switch self {
        case .invatare: .mage
        case .activitateFizica: .paladin
        case .sanatate: .druid
        case .disciplina: .guardian
        case .creativitate: .artisan
        }
    }
}

public enum FamilieCosmetica: String, Codable, CaseIterable, Sendable {
    case mage
    case paladin
    case druid
    case guardian
    case artisan

    public var titlu: String {
        switch self {
        case .mage: "Mage"
        case .paladin: "Paladin"
        case .druid: "Druid"
        case .guardian: "Guardian"
        case .artisan: "Artisan"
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
    public var tip: TipObicei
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

public enum RezultatObiceiZi: String, Codable, Sendable {
    case inAsteptare
    case completat
    case ratat
    case evitat
    case abatere
    case necunoscut
    case pauza
}

public struct IntrareInstantaneuZi: Codable, Equatable, Identifiable, Sendable {
    public let obiceiID: UUID
    public var nume: String?
    public var tip: TipObicei?
    public var obiectiv: Int?
    public var unitate: UnitateObiectiv?
    public var frecventa: FrecventaObicei?
    public var categorie: CategorieObicei?
    public var rezultat: RezultatObiceiZi
    public var rezultatSaptamanal: RezultatObiceiZi?

    public var id: UUID { obiceiID }

    public init(
        obiceiID: UUID,
        nume: String? = nil,
        tip: TipObicei? = nil,
        obiectiv: Int? = nil,
        unitate: UnitateObiectiv? = nil,
        frecventa: FrecventaObicei? = nil,
        categorie: CategorieObicei? = nil,
        rezultat: RezultatObiceiZi,
        rezultatSaptamanal: RezultatObiceiZi? = nil
    ) {
        self.obiceiID = obiceiID
        self.nume = nume
        self.tip = tip
        self.obiectiv = obiectiv
        self.unitate = unitate
        self.frecventa = frecventa
        self.categorie = categorie
        self.rezultat = rezultat
        self.rezultatSaptamanal = rezultatSaptamanal
    }

    private enum CodingKeys: String, CodingKey {
        case obiceiID, nume, tip, obiectiv, unitate, frecventa, categorie, rezultat, rezultatSaptamanal
    }

    public init(from decoder: Decoder) throws {
        let valori = try decoder.container(keyedBy: CodingKeys.self)
        obiceiID = try valori.decode(UUID.self, forKey: .obiceiID)
        nume = try valori.decodeIfPresent(String.self, forKey: .nume)
        tip = try valori.decodeIfPresent(TipObicei.self, forKey: .tip)
        obiectiv = try valori.decodeIfPresent(Int.self, forKey: .obiectiv)
        unitate = try valori.decodeIfPresent(UnitateObiectiv.self, forKey: .unitate)
        frecventa = try valori.decodeIfPresent(FrecventaObicei.self, forKey: .frecventa)
        categorie = try valori.decodeIfPresent(CategorieObicei.self, forKey: .categorie)
        rezultat = try valori.decode(RezultatObiceiZi.self, forKey: .rezultat)
        rezultatSaptamanal = try valori.decodeIfPresent(RezultatObiceiZi.self, forKey: .rezultatSaptamanal)
    }

    public func encode(to encoder: Encoder) throws {
        var valori = encoder.container(keyedBy: CodingKeys.self)
        try valori.encode(obiceiID, forKey: .obiceiID)
        try valori.encodeIfPresent(nume, forKey: .nume)
        try valori.encodeIfPresent(tip, forKey: .tip)
        try valori.encodeIfPresent(obiectiv, forKey: .obiectiv)
        try valori.encodeIfPresent(unitate, forKey: .unitate)
        try valori.encodeIfPresent(frecventa, forKey: .frecventa)
        try valori.encodeIfPresent(categorie, forKey: .categorie)
        try valori.encode(rezultat, forKey: .rezultat)
        try valori.encodeIfPresent(rezultatSaptamanal, forKey: .rezultatSaptamanal)
    }
}

public enum TipEvenimentRPG: String, Codable, Sendable {
    case lovituraBoss
    case regenerareBoss
    case pragAtins
}

public struct EvenimentRPGInstantaneu: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let obiceiID: UUID?
    public let tip: TipEvenimentRPG
    public let valoare: Int

    public init(id: String, obiceiID: UUID?, tip: TipEvenimentRPG, valoare: Int) {
        self.id = id
        self.obiceiID = obiceiID
        self.tip = tip
        self.valoare = valoare
    }
}

public struct InstantaneuZi: Codable, Equatable, Identifiable, Sendable {
    public let zi: ZiCalendaristica
    public var intrari: [IntrareInstantaneuZi]
    public var evenimenteRPG: [EvenimentRPGInstantaneu]
    public var esteFinalizat: Bool

    public var id: String { zi.id }

    public init(
        zi: ZiCalendaristica,
        intrari: [IntrareInstantaneuZi] = [],
        evenimenteRPG: [EvenimentRPGInstantaneu] = [],
        esteFinalizat: Bool = false
    ) {
        self.zi = zi
        self.intrari = intrari
        self.evenimenteRPG = evenimenteRPG
        self.esteFinalizat = esteFinalizat
    }
}

public struct PozitieCladireObicei: Codable, Equatable, Identifiable, Sendable {
    public let obiceiID: UUID
    public let x: Double
    public let y: Double
    public let tipCladire: TipCladireObicei

    public var id: UUID { obiceiID }

    public init(
        obiceiID: UUID,
        x: Double,
        y: Double,
        tipCladire: TipCladireObicei = .locuinta
    ) {
        self.obiceiID = obiceiID
        self.x = x
        self.y = y
        self.tipCladire = tipCladire
    }

    private enum CodingKeys: String, CodingKey {
        case obiceiID, x, y, tipCladire
    }

    public init(from decoder: Decoder) throws {
        let valori = try decoder.container(keyedBy: CodingKeys.self)
        obiceiID = try valori.decode(UUID.self, forKey: .obiceiID)
        x = try valori.decode(Double.self, forKey: .x)
        y = try valori.decode(Double.self, forKey: .y)
        tipCladire = try valori.decodeIfPresent(TipCladireObicei.self, forKey: .tipCladire) ?? .locuinta
    }

    public func encode(to encoder: Encoder) throws {
        var valori = encoder.container(keyedBy: CodingKeys.self)
        try valori.encode(obiceiID, forKey: .obiceiID)
        try valori.encode(x, forKey: .x)
        try valori.encode(y, forKey: .y)
        try valori.encode(tipCladire, forKey: .tipCladire)
    }
}

public enum TipCladireObicei: String, Codable, Sendable {
    case biblioteca
    case arena
    case fantana
    case sanctuar
    case atelier
    case locuinta

    public static func recomandat(pentru categorie: CategorieObicei?) -> Self {
        switch categorie {
        case .invatare: .biblioteca
        case .activitateFizica: .arena
        case .sanatate: .fantana
        case .disciplina: .sanctuar
        case .creativitate: .atelier
        case nil: .locuinta
        }
    }
}

public struct StareObiceiuri: Codable, Equatable, Sendable {
    public var obiceiuri: [Obicei]
    public var completari: [CompletareObicei]
    public var instantaneeZilnice: [InstantaneuZi]
    public var pozitiiCladiri: [PozitieCladireObicei]

    public init(
        obiceiuri: [Obicei] = [],
        completari: [CompletareObicei] = [],
        instantaneeZilnice: [InstantaneuZi] = [],
        pozitiiCladiri: [PozitieCladireObicei] = []
    ) {
        self.obiceiuri = obiceiuri
        self.completari = completari
        self.instantaneeZilnice = instantaneeZilnice
        self.pozitiiCladiri = pozitiiCladiri
    }

    private enum CodingKeys: String, CodingKey {
        case obiceiuri
        case completari
        case instantaneeZilnice
        case pozitiiCladiri
    }

    public init(from decoder: Decoder) throws {
        let valori = try decoder.container(keyedBy: CodingKeys.self)
        obiceiuri = try valori.decodeIfPresent([Obicei].self, forKey: .obiceiuri) ?? []
        completari = try valori.decodeIfPresent([CompletareObicei].self, forKey: .completari) ?? []
        instantaneeZilnice = try valori.decodeIfPresent([InstantaneuZi].self, forKey: .instantaneeZilnice) ?? []
        pozitiiCladiri = try valori.decodeIfPresent([PozitieCladireObicei].self, forKey: .pozitiiCladiri) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var valori = encoder.container(keyedBy: CodingKeys.self)
        try valori.encode(obiceiuri, forKey: .obiceiuri)
        try valori.encode(completari, forKey: .completari)
        try valori.encode(instantaneeZilnice, forKey: .instantaneeZilnice)
        try valori.encode(pozitiiCladiri, forKey: .pozitiiCladiri)
    }
}
