import Foundation

struct RandObiceiRemote: Decodable {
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
    let arhivatLa: String?
    let stersLa: String?
    let revizie: Int64
    enum CodingKeys: String, CodingKey {
        case id, nume = "name", tip = "habit_type", dificultate = "difficulty", categorie = "category"
        case obiectiv = "goal_value", unitate = "goal_unit", frecventa = "frequency_type"
        case tintaSaptamanala = "weekly_target", dataCrearii = "created_at"
        case arhivatLa = "archived_at", stersLa = "deleted_at", revizie = "revision"
    }
}

struct RandCompletareRemote: Decodable {
    let obiceiID: UUID
    let zi: String
    let rezultat: String
    let stearsaLa: String?
    let revizie: Int64
    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", zi = "completed_on", rezultat = "outcome"
        case stearsaLa = "deleted_at", revizie = "revision"
    }
}

struct RandInstantaneuRemote: Decodable {
    let id: UUID
    let zi: String
    let esteFinalizat: Bool
    let stersLa: String?
    let revizie: Int64
    enum CodingKeys: String, CodingKey {
        case id, zi = "snapshot_date", esteFinalizat = "is_finalized", stersLa = "deleted_at", revizie = "revision"
    }
}

struct RandIntrareInstantaneuRemote: Decodable {
    let idInstantaneu: UUID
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
        case idInstantaneu = "snapshot_id", obiceiID = "habit_id", nume = "habit_name"
        case tip = "habit_type", obiectiv = "goal_value", unitate = "goal_unit"
        case frecventa = "frequency_type", tintaSaptamanala = "weekly_target"
        case rezultat = "daily_result", rezultatSaptamanal = "weekly_result"
    }
}

struct RandCladireRemote: Decodable {
    let obiceiID: UUID
    let tip: String
    let x: Double
    let y: Double
    let revizie: Int64
    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", tip = "building_type", x = "position_x", y = "position_y", revizie = "revision"
    }
}

struct RandProfilRemote: Decodable {
    let numeAfisat: String?
    let revizie: Int64
    enum CodingKeys: String, CodingKey { case numeAfisat = "display_name", revizie = "revision" }
}

struct RandPreferinteRemote: Decodable {
    let tema: String
    let modAspect: String
    let accent: String
    let sunete: Bool
    let haptice: Bool
    let animatii: Bool
    let mementoActiv: Bool
    let mementoMinute: Int
    let revizie: Int64

    enum CodingKeys: String, CodingKey {
        case tema = "theme", modAspect = "appearance_mode", accent
        case sunete = "sounds_enabled", haptice = "haptics_enabled"
        case animatii = "animations_enabled", mementoActiv = "daily_reminder_enabled"
        case mementoMinute = "daily_reminder_minute", revizie = "revision"
    }
}

struct RandPersonajRemote: Decodable {
    let nume: String?
    let clasa: String?
    let gen: String?
    let appearance: AspectPersonajSincronizare?
    let palette: PaletaPersonaj?
    let revizie: Int64

    enum CodingKeys: String, CodingKey {
        case nume = "display_name"
        case clasa = "character_class"
        case gen = "gender"
        case appearance
        case palette
        case revizie = "revision"
    }
}

struct RandEchipamentRemote: Decodable {
    let slot: String
    let identificatorObiect: String?
    let stersLa: String?
    let revizie: Int64

    enum CodingKeys: String, CodingKey {
        case slot
        case identificatorObiect = "item_code"
        case stersLa = "deleted_at"
        case revizie = "revision"
    }
}

struct RandInventarCosmeticRemote: Decodable {
    let identificatorObiect: String
    enum CodingKeys: String, CodingKey { case identificatorObiect = "item_code" }
}

struct RandCatalogCosmeticRemote: Decodable {
    let identificatorObiect: String
    let slot: String
    enum CodingKeys: String, CodingKey {
        case identificatorObiect = "item_code"
        case slot
    }
}
