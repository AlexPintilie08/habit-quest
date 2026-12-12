import Foundation

struct LotSincronizare: Codable {
    let pOperationID: UUID
    let pOperations: [OperatieSincronizare]
    private var functieSalvata: String?

    var functieRPC: String { functieSalvata ?? "apply_habit_sync_batch" }

    enum CodingKeys: String, CodingKey {
        case pOperationID = "p_operation_id"
        case pOperations = "p_operations"
        case functieSalvata = "sync_function"
    }

    init(pOperationID: UUID, pOperations: [OperatieSincronizare], functieRPC: String = "apply_habit_sync_batch") {
        self.pOperationID = pOperationID
        self.pOperations = pOperations
        functieSalvata = functieRPC == "apply_habit_sync_batch" ? nil : functieRPC
    }
}

struct OperatieSincronizare: Codable {
    let tip: String
    let cheie: String
    let revizieDeBaza: Int64
    let date: PayloadSincronizare

    enum CodingKeys: String, CodingKey {
        case tip = "type"
        case cheie = "key"
        case revizieDeBaza = "base_revision"
        case date = "data"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tip, forKey: .tip)
        try container.encode(cheie, forKey: .cheie)
        try container.encode(revizieDeBaza, forKey: .revizieDeBaza)
        try container.encode(date, forKey: .date)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tip = try container.decode(String.self, forKey: .tip)
        cheie = try container.decode(String.self, forKey: .cheie)
        revizieDeBaza = try container.decode(Int64.self, forKey: .revizieDeBaza)
        let dataContainer = try container.superDecoder(forKey: .date)
        switch tip {
        case "habit": date = .obicei(try ObiceiSyncPayload(from: dataContainer))
        case "completion": date = .completare(try CompletareSyncPayload(from: dataContainer))
        case "snapshot": date = .instantaneu(try InstantaneuSyncPayload(from: dataContainer))
        case "building": date = .cladire(try CladireSyncPayload(from: dataContainer))
        case "profile": date = .profil(try ProfilSyncPayload(from: dataContainer))
        case "preferences": date = .preferinte(try PreferinteSyncPatch(from: dataContainer))
        case "character": date = .personaj(try PatchPersonajSincronizare(from: dataContainer))
        case "equipment": date = .echipament(try PatchEchipamentSincronizare(from: dataContainer))
        default: throw DecodingError.dataCorruptedError(forKey: .tip, in: container, debugDescription: "Tip de operație necunoscut.")
        }
    }

    init(tip: String, cheie: String, revizieDeBaza: Int64, date: PayloadSincronizare) {
        self.tip = tip
        self.cheie = cheie
        self.revizieDeBaza = revizieDeBaza
        self.date = date
    }
}

enum PayloadSincronizare: Encodable {
    case obicei(ObiceiSyncPayload)
    case completare(CompletareSyncPayload)
    case instantaneu(InstantaneuSyncPayload)
    case cladire(CladireSyncPayload)
    case profil(ProfilSyncPayload)
    case preferinte(PreferinteSyncPatch)
    case personaj(PatchPersonajSincronizare)
    case echipament(PatchEchipamentSincronizare)

    func encode(to encoder: Encoder) throws {
        switch self {
        case let .obicei(valoare): try valoare.encode(to: encoder)
        case let .completare(valoare): try valoare.encode(to: encoder)
        case let .instantaneu(valoare): try valoare.encode(to: encoder)
        case let .cladire(valoare): try valoare.encode(to: encoder)
        case let .profil(valoare): try valoare.encode(to: encoder)
        case let .preferinte(valoare): try valoare.encode(to: encoder)
        case let .personaj(valoare): try valoare.encode(to: encoder)
        case let .echipament(valoare): try valoare.encode(to: encoder)
        }
    }
}

struct ObiceiSyncPayload: Codable {
    let id: UUID
    let nume: String
    let tip: String
    let dificultate: String?
    let categorie: String?
    let obiectiv: Int
    let unitate: String
    let frecventa: String
    let tintaSaptamanala: Int?
    let dataCrearii: String
    let arhivat: Bool
    let sters: Bool

    enum CodingKeys: String, CodingKey {
        case id, nume = "name", tip = "habit_type", dificultate = "difficulty"
        case categorie = "category", obiectiv = "goal_value", unitate = "goal_unit"
        case frecventa = "frequency_type", tintaSaptamanala = "weekly_target"
        case dataCrearii = "created_at", arhivat = "archived", sters = "deleted"
    }
}

struct CompletareSyncPayload: Codable {
    let obiceiID: UUID
    let zi: String
    let rezultat: String
    let dataCompletarii: String
    let stearsa: Bool

    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", zi = "completed_on", rezultat = "outcome"
        case dataCompletarii = "completed_at", stearsa = "deleted"
    }
}

struct IntrareSyncPayload: Codable {
    let obiceiID: UUID
    let nume: String?
    let tip: String?
    let obiectiv: Int?
    let unitate: String?
    let frecventa: String?
    let tintaSaptamanala: Int?
    let rezultat: String
    let rezultatSaptamanal: String?

    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", nume = "habit_name", tip = "habit_type"
        case obiectiv = "goal_value", unitate = "goal_unit", frecventa = "frequency_type"
        case tintaSaptamanala = "weekly_target", rezultat = "daily_result", rezultatSaptamanal = "weekly_result"
    }
}

struct InstantaneuSyncPayload: Codable {
    let zi: String
    let esteFinalizat: Bool
    let intrari: [IntrareSyncPayload]
    let sters: Bool

    enum CodingKeys: String, CodingKey {
        case zi = "snapshot_date", esteFinalizat = "is_finalized", intrari = "entries", sters = "deleted"
    }
}

struct CladireSyncPayload: Codable {
    let obiceiID: UUID
    let tip: String
    let x: Double
    let y: Double

    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", tip = "building_type", x = "position_x", y = "position_y"
    }
}

struct ProfilSyncPayload: Codable {
    let numeAfisat: String
    enum CodingKeys: String, CodingKey { case numeAfisat = "display_name" }
}

struct PreferinteSyncPatch: Codable {
    let tema: String?
    let modAspect: String?
    let accent: String?
    let sunete: Bool?
    let haptice: Bool?
    let animatii: Bool?
    let mementoActiv: Bool?
    let mementoMinute: Int?

    enum CodingKeys: String, CodingKey {
        case tema = "theme", modAspect = "appearance_mode", accent
        case sunete = "sounds_enabled", haptice = "haptics_enabled"
        case animatii = "animations_enabled", mementoActiv = "daily_reminder_enabled"
        case mementoMinute = "daily_reminder_minute"
    }
}
