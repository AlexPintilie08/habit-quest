import Foundation
import Observation

public struct ResurseProgresie: Codable, Equatable, Sendable {
    public var aur: Int
    public var lemn: Int
    public var piatra: Int
    public var cristale: Int

    public init(aur: Int = 0, lemn: Int = 0, piatra: Int = 0, cristale: Int = 0) {
        self.aur = aur
        self.lemn = lemn
        self.piatra = piatra
        self.cristale = cristale
    }

    public func poateAcoperi(_ cost: Self) -> Bool {
        aur >= cost.aur && lemn >= cost.lemn && piatra >= cost.piatra && cristale >= cost.cristale
    }
}

public struct PunctActivitateProgresie: Identifiable, Equatable, Sendable {
    public let zi: Date
    public let completari: Int
    public let experienta: Int

    public var id: Date { zi }
}

public struct ZiProgresie: Identifiable, Equatable, Sendable {
    public let zi: Date
    public let completariActive: Int
    public let evenimenteIstorice: Int

    public var id: Date { zi }
}

public struct SerieObiceiProgresie: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let nume: String
    public let serieCurenta: Int
    public let record: Int
    public let unitate: String
}

public struct StatisticaCategorieProgresie: Identifiable, Equatable, Sendable {
    public let categorie: CategorieObicei
    public let experienta: Int
    public let completari: Int

    public var id: CategorieObicei { categorie }
}

public struct TranzactieProgresie: Identifiable, Equatable, Sendable {
    public let id: String
    public let titlu: String
    public let detalii: String
    public let data: Date
    public let resurse: ResurseProgresie
    public let esteCheltuiala: Bool
}

public struct RaportProgresie: Equatable, Sendable {
    public let experientaTotala: Int
    public let nivel: Int
    public let experientaInNivel: Int
    public let experientaUrmatorNivel: Int
    public let progresNivel: Double
    public let completariActive: Int
    public let completariIstorice: Int
    public let completariUltimele7Zile: Int
    public let completariUltimele30Zile: Int
    public let streakCurent: Int
    public let streakRecord: Int
    public let zilePerfecte: Int
    public let resurse: ResurseProgresie
    public let activitateUltimele7Zile: [PunctActivitateProgresie]
    public let activitateUltimele30Zile: [PunctActivitateProgresie]
    public let rataCompletare7Zile: Double
    public let rataCompletare30Zile: Double
    public let istoricZilnic: [ZiProgresie]
    public let seriiObiceiuri: [SerieObiceiProgresie]
    public let statisticiCategorii: [StatisticaCategorieProgresie]

    public var titluAventurier: String {
        switch nivel {
        case 1...4: "Începător"
        case 5...9: "Aventurier"
        default: "Veteran"
        }
    }
}

public struct MisiuneProgresie: Identifiable, Equatable, Sendable {
    public let id: String
    public let titlu: String
    public let descriere: String
    public let progres: Int
    public let obiectiv: Int
    public let recompensaXP: Int
    public let recompensa: ResurseProgresie
    public let esteRevendicata: Bool

    public var esteCompletata: Bool { progres >= obiectiv }
}

public struct RealizareProgresie: Identifiable, Equatable, Sendable {
    public let id: String
    public let titlu: String
    public let descriere: String
    public let simbol: String
    public let progres: Int
    public let obiectiv: Int
    public let esteDeblocata: Bool
}

public struct RegiuneProgresie: Identifiable, Equatable, Sendable {
    public let id: String
    public let titlu: String
    public let descriere: String
    public let experientaNecesara: Int
    public let esteDeblocata: Bool
    public let esteExplorata: Bool
}

public enum CladireSat: String, CaseIterable, Identifiable, Codable, Sendable {
    case casa
    case fierarie
    case biblioteca
    case gradina
    case breasla
    case primarie

    public var id: String { rawValue }

    public var titlu: String {
        switch self {
        case .casa: "Casa aventurierului"
        case .fierarie: "Fierărie"
        case .biblioteca: "Bibliotecă"
        case .gradina: "Grădină"
        case .breasla: "Breasla aventurierilor"
        case .primarie: "Primărie"
        }
    }

    public var descriere: String {
        switch self {
        case .casa: "Locul din care pornește fiecare aventură."
        case .fierarie: "Atelierul în care sunt păstrate echipamentele."
        case .biblioteca: "Un loc pentru cunoaștere și reflecție."
        case .gradina: "Un spațiu care crește odată cu consecvența."
        case .breasla: "Casa obiectivelor și a noilor provocări."
        case .primarie: "Centrul comunității și al satului."
        }
    }

    public var simbol: String {
        switch self {
        case .casa: "house.fill"
        case .fierarie: "hammer.fill"
        case .biblioteca: "books.vertical.fill"
        case .gradina: "leaf.fill"
        case .breasla: "flag.fill"
        case .primarie: "building.2.fill"
        }
    }
}

public struct StareCladireProgresie: Identifiable, Equatable, Sendable {
    public let cladire: CladireSat
    public let nivel: Int
    public let costUrmator: ResurseProgresie?

    public var id: String { cladire.id }
}

@MainActor
@Observable
public final class MotorProgresie {
    public internal(set) var raport = RaportProgresie(
        experientaTotala: 0,
        nivel: 1,
        experientaInNivel: 0,
        experientaUrmatorNivel: 100,
        progresNivel: 0,
        completariActive: 0,
        completariIstorice: 0,
        completariUltimele7Zile: 0,
        completariUltimele30Zile: 0,
        streakCurent: 0,
        streakRecord: 0,
        zilePerfecte: 0,
        resurse: ResurseProgresie(),
        activitateUltimele7Zile: [],
        activitateUltimele30Zile: [],
        rataCompletare7Zile: 0,
        rataCompletare30Zile: 0,
        istoricZilnic: [],
        seriiObiceiuri: [],
        statisticiCategorii: []
    )
    public internal(set) var mesajEroare: String?

    @ObservationIgnored var starePersistenta: StareProgresie
    @ObservationIgnored var stareObiceiuriCurenta = StareObiceiuri()
    @ObservationIgnored let defaults: UserDefaults
    @ObservationIgnored let calendar: Calendar
    @ObservationIgnored let dataCurenta: () -> Date

    static let cheiePersistenta = "progresieHabitQuest"
    private static let praguriStreak = [3, 7, 14, 30, 60, 100]

    public init(
        defaults: UserDefaults = .standard,
        calendar: Calendar = .autoupdatingCurrent,
        dataCurenta: @escaping () -> Date = { Date() }
    ) {
        self.defaults = defaults
        self.calendar = calendar
        self.dataCurenta = dataCurenta
        if let date = defaults.data(forKey: Self.cheiePersistenta),
           let stare = try? JSONDecoder().decode(StareProgresie.self, from: date) {
            starePersistenta = stare
        } else {
            starePersistenta = StareProgresie()
        }
        actualizeazaRaport(la: dataCurenta())
    }

    public func reconciliaza(cu stareObiceiuri: StareObiceiuri, la data: Date? = nil) {
        let data = data ?? dataCurenta()
        stareObiceiuriCurenta = stareObiceiuri
        var stareNoua = starePersistenta
        let obiceiuriDupaID = stareObiceiuri.obiceiuri.reduce(into: [UUID: Obicei]()) { rezultat, obicei in
            rezultat[obicei.id] = obicei
        }
        let completariCurente = Set(stareObiceiuri.completari.map(\.id))
        let completariDupaID = stareObiceiuri.completari.reduce(into: [String: CompletareObicei]()) {
            rezultat, completare in
            rezultat[completare.id] = completare
        }

        for eveniment in stareNoua.evenimenteCompletare.indices {
            let id = stareNoua.evenimenteCompletare[eveniment].id
            stareNoua.evenimenteCompletare[eveniment].esteActiv = completariCurente.contains(id)
        }

        let iduriExistente = Set(stareNoua.evenimenteCompletare.map(\.id))
        for completare in stareObiceiuri.completari where !iduriExistente.contains(completare.id) {
            guard let obicei = obiceiuriDupaID[completare.obiceiID] else { continue }
            stareNoua.evenimenteCompletare.append(
                EvenimentCompletare(
                    id: completare.id,
                    zi: completare.zi,
                    xp: obicei.dificultate?.experienta ?? DificultateObicei.usor.experienta,
                    categorie: obicei.categorie,
                    esteActiv: true
                )
            )
        }

        if !stareNoua.categoriiCompletariMigrata {
            for index in stareNoua.evenimenteCompletare.indices {
                let id = stareNoua.evenimenteCompletare[index].id
                guard stareNoua.evenimenteCompletare[index].categorie == nil,
                      let completare = completariDupaID[id],
                      let obicei = obiceiuriDupaID[completare.obiceiID] else { continue }
                stareNoua.evenimenteCompletare[index].categorie = obicei.categorie
            }
            stareNoua.categoriiCompletariMigrata = true
        }

        stareNoua.completariIstoriceMaxime = max(
            stareNoua.completariIstoriceMaxime,
            stareNoua.evenimenteCompletare.count
        )

        inregistreazaZilePerfecte(in: &stareNoua, din: stareObiceiuri, la: data)

        let streakuri = calculeazaStreakuri(din: stareObiceiuri, panaLa: data)
        stareNoua.streakRecord = max(stareNoua.streakRecord, streakuri.record)
        for prag in Self.praguriStreak where stareNoua.streakRecord >= prag {
            stareNoua.milestonesStreak.insert(prag)
        }

        let xp = experienta(din: stareNoua)
        let nivel = nivelPentru(xp).nivel
        if nivel >= 2 {
            for nivelAtins in 2...nivel {
                let id = "nivel-recompensa-\(nivelAtins)"
                guard !stareNoua.recompenseMisiuni.contains(where: { $0.id == id }) else { continue }
                stareNoua.recompenseMisiuni.append(
                    RecompensaMisiune(
                        id: id,
                        xp: 0,
                        resurse: ResurseProgresie(
                            aur: 10 + nivelAtins * 5,
                            lemn: nivelAtins.isMultiple(of: 3) ? 1 : 0,
                            piatra: nivelAtins.isMultiple(of: 5) ? 1 : 0
                        ),
                        data: data
                    )
                )
            }
        }
        if nivel >= 5 { stareNoua.realizari.insert("nivel-5") }
        if stareNoua.completariIstoriceMaxime >= 1 { stareNoua.realizari.insert("primii-pasi") }
        if stareNoua.completariIstoriceMaxime >= 10 { stareNoua.realizari.insert("10-completari") }
        if stareNoua.completariIstoriceMaxime >= 100 { stareNoua.realizari.insert("100-completari") }
        if !stareNoua.zilePerfecte.isEmpty { stareNoua.realizari.insert("zi-perfecta") }
        if stareNoua.streakRecord >= 7 { stareNoua.realizari.insert("streak-7") }

        let praguriRegiuni = pragExperientaRegiuni
        for regiune in praguriRegiuni where xp >= regiune.prag {
            stareNoua.regiuniDeblocate.insert(regiune.id)
        }

        if stareNoua != starePersistenta {
            salveaza(stareNoua)
        } else {
            actualizeazaRaport(la: data)
        }
    }

    @discardableResult
    public func reseteaza() -> Bool {
        salveaza(StareProgresie())
    }

}

struct EvenimentCompletare: Codable, Equatable {
    let id: String
    let zi: ZiCalendaristica
    let xp: Int
    var categorie: CategorieObicei?
    var esteActiv: Bool
}

struct RecompensaMisiune: Codable, Equatable {
    let id: String
    let xp: Int
    let resurse: ResurseProgresie
    let data: Date
}

struct CheltuialaProgresie: Codable, Equatable {
    let id: String
    let cladire: CladireSat
    let nivel: Int
    let resurse: ResurseProgresie
    let data: Date
}

struct StareProgresie: Codable, Equatable {
    var evenimenteCompletare: [EvenimentCompletare] = []
    var zilePerfecte: Set<String> = []
    var milestonesStreak: Set<Int> = []
    var realizari: Set<String> = []
    var regiuniDeblocate: Set<String> = []
    var regiuniExplorate: Set<String> = []
    var completariIstoriceMaxime = 0
    var streakRecord = 0
    var recompenseMisiuni: [RecompensaMisiune] = []
    var cheltuieli: [CheltuialaProgresie] = []
    var niveluriCladiri: [String: Int] = [:]
    var categoriiCompletariMigrata = false

    private enum CodingKeys: String, CodingKey {
        case evenimenteCompletare, zilePerfecte, milestonesStreak, realizari
        case regiuniDeblocate, regiuniExplorate, completariIstoriceMaxime, streakRecord
        case recompenseMisiuni, cheltuieli, niveluriCladiri, categoriiCompletariMigrata
    }

    init() {}

    init(from decoder: Decoder) throws {
        let valori = try decoder.container(keyedBy: CodingKeys.self)
        evenimenteCompletare = try valori.decodeIfPresent([EvenimentCompletare].self, forKey: .evenimenteCompletare) ?? []
        zilePerfecte = try valori.decodeIfPresent(Set<String>.self, forKey: .zilePerfecte) ?? []
        milestonesStreak = try valori.decodeIfPresent(Set<Int>.self, forKey: .milestonesStreak) ?? []
        realizari = try valori.decodeIfPresent(Set<String>.self, forKey: .realizari) ?? []
        regiuniDeblocate = try valori.decodeIfPresent(Set<String>.self, forKey: .regiuniDeblocate) ?? []
        regiuniExplorate = try valori.decodeIfPresent(Set<String>.self, forKey: .regiuniExplorate) ?? []
        completariIstoriceMaxime = try valori.decodeIfPresent(Int.self, forKey: .completariIstoriceMaxime) ?? 0
        streakRecord = try valori.decodeIfPresent(Int.self, forKey: .streakRecord) ?? 0
        recompenseMisiuni = try valori.decodeIfPresent([RecompensaMisiune].self, forKey: .recompenseMisiuni) ?? []
        cheltuieli = try valori.decodeIfPresent([CheltuialaProgresie].self, forKey: .cheltuieli) ?? []
        niveluriCladiri = try valori.decodeIfPresent([String: Int].self, forKey: .niveluriCladiri) ?? [:]
        categoriiCompletariMigrata = try valori.decodeIfPresent(Bool.self, forKey: .categoriiCompletariMigrata) ?? false
    }
}
