import Foundation
import MotorObiceiuri
import SwiftUI
import UIKit

struct PozitieLume3D: Codable, Equatable {
    let x: Float
    let z: Float
}

enum TipCladireLume3D: String, Equatable {
    case casa
    case fantana
    case atelier
    case biblioteca
    case sanctuar
    case gradina
}

struct CladireLume3D: Identifiable, Equatable {
    let id: UUID
    let nume: String
    let tip: TipCladireLume3D
    let pozitie: PozitieLume3D
    let completariSaptamana: Int
    let obiectivSaptamana: Int
    let nivel: Int
    let esteActiva: Bool

    var progresSaptamanal: Double {
        guard obiectivSaptamana > 0 else { return 0 }
        return min(1, Double(completariSaptamana) / Double(obiectivSaptamana))
    }
}

struct NodJourneyLume3D: Identifiable, Equatable {
    let data: Date
    let completari: Int
    let esteTrecut: Bool
    let estePrezent: Bool
    let esteViitor: Bool
    let areAbatere: Bool

    var id: Date { data }
}

enum ModScenaLume3D: Equatable {
    case sat
    case journey
}

struct CuloareScenaLume3D: Equatable {
    let rosu: Float
    let verde: Float
    let albastru: Float

    init(_ color: Color) {
        let culoare = UIColor(color).resolvedColor(with: .current)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        culoare.getRed(&r, green: &g, blue: &b, alpha: &a)
        rosu = Float(r)
        verde = Float(g)
        albastru = Float(b)
    }

    init(hex: UInt32) {
        rosu = Float((hex >> 16) & 0xFF) / 255
        verde = Float((hex >> 8) & 0xFF) / 255
        albastru = Float(hex & 0xFF) / 255
    }

    var uiColor: UIColor {
        UIColor(red: CGFloat(rosu), green: CGFloat(verde), blue: CGFloat(albastru), alpha: 1)
    }

    func amestecata(cu alta: CuloareScenaLume3D, proportie: Float) -> CuloareScenaLume3D {
        let procent = min(1, max(0, proportie))
        return CuloareScenaLume3D(
            rosu: rosu + (alta.rosu - rosu) * procent,
            verde: verde + (alta.verde - verde) * procent,
            albastru: albastru + (alta.albastru - albastru) * procent
        )
    }

    init(rosu: Float, verde: Float, albastru: Float) {
        self.rosu = rosu
        self.verde = verde
        self.albastru = albastru
    }
}

struct PaletaScenaLume3D: Equatable {
    let fundal: CuloareScenaLume3D
    let actiune: CuloareScenaLume3D
    let progres: CuloareScenaLume3D
    let esteIntunecata: Bool

    init(culori: CuloriHabitQuest) {
        fundal = CuloareScenaLume3D(culori.fundalPrincipal)
        actiune = CuloareScenaLume3D(culori.actiune)
        progres = CuloareScenaLume3D(culori.progres)
        esteIntunecata = culori.intunecat
    }
}

struct ConfiguratieScenaLume3D: Equatable {
    let mod: ModScenaLume3D
    let cladiri: [CladireLume3D]
    let noduri: [NodJourneyLume3D]
    let dataSelectata: Date
    let personaj: Personaj
    let paleta: PaletaScenaLume3D
    var idConstructieSelectata: UUID?

    var razaSatului: Float {
        let distantaMaxima = cladiri.map { pozitie in
            sqrt(pozitie.pozitie.x * pozitie.pozitie.x + pozitie.pozitie.z * pozitie.pozitie.z)
        }.max() ?? 0
        return max(3.2, distantaMaxima + 1.8)
    }
}

enum ConstructorLume3D {
    private static let cheiePozitii = "habitQuestPozitiiConstructiiLume3D"

    static func cladiri(
        din stare: StareObiceiuri,
        la data: Date,
        calendar: Calendar = .autoupdatingCurrent,
        defaults: UserDefaults = .standard
    ) -> [CladireLume3D] {
        let obiceiuri = stare.obiceiuri
            .filter { $0.tip == .pozitiv }
            .sorted { $0.id.uuidString < $1.id.uuidString }
        let pozitii = pozitii(pentru: obiceiuri.map(\.id), defaults: defaults)
        let azi = calendar.startOfDay(for: data)

        return obiceiuri.compactMap { obicei in
            guard let pozitie = pozitii[obicei.id] else { return nil }
            let completari = Set(stare.completari
                .filter { $0.obiceiID == obicei.id }
                .compactMap { $0.zi.data(in: calendar) }
                .map { calendar.startOfDay(for: $0) })
            let intervalSaptamana = calendar.dateInterval(of: .weekOfYear, for: azi)
            let inceputSaptamana = intervalSaptamana?.start ?? calendar.date(byAdding: .day, value: -6, to: azi) ?? azi
            let numarSaptamana = completari.filter { $0 >= inceputSaptamana && $0 <= azi }.count
            let tinta = obiectivSaptamanal(pentru: obicei.frecventa)
            let nivel = nivelSaptamanal(
                pentru: obicei,
                completari: completari,
                data: azi,
                calendar: calendar,
                tinta: tinta
            )

            return CladireLume3D(
                id: obicei.id,
                nume: obicei.nume,
                tip: tipCladire(pentru: obicei),
                pozitie: pozitie,
                completariSaptamana: numarSaptamana,
                obiectivSaptamana: tinta,
                nivel: nivel,
                esteActiva: obicei.esteActiv
            )
        }
    }

    static func noduri(
        progresie: RaportProgresie,
        stare: StareObiceiuri,
        in interval: ClosedRange<Date>,
        azi: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [NodJourneyLume3D] {
        let start = calendar.startOfDay(for: interval.lowerBound)
        let final = calendar.startOfDay(for: interval.upperBound)
        guard start <= final else { return [] }

        let numarZile = calendar.dateComponents([.day], from: start, to: final).day ?? 0
        let istoric = Dictionary(uniqueKeysWithValues: progresie.istoricZilnic.map {
            (calendar.startOfDay(for: $0.zi), $0.evenimenteIstorice)
        })
        let completariObiceiuri = Dictionary(grouping: stare.completari, by: \.obiceiID)
            .mapValues { completari in
                Set(completari.compactMap { $0.zi.data(in: calendar).map(calendar.startOfDay(for:)) })
            }
        let obiceiuriActive = stare.obiceiuri.filter { $0.esteActiv && $0.tip == .pozitiv }
        let ziAzi = calendar.startOfDay(for: azi)

        return (0...numarZile).compactMap { index in
            guard let data = calendar.date(byAdding: .day, value: index, to: start) else { return nil }
            let zi = calendar.startOfDay(for: data)
            let esteViitor = zi > ziAzi
            let areAbatere = !esteViitor && areTargetNerespectat(
                in: zi,
                obiceiuri: obiceiuriActive,
                completari: completariObiceiuri,
                azi: ziAzi,
                calendar: calendar
            )

            return NodJourneyLume3D(
                data: zi,
                completari: istoric[zi, default: 0],
                esteTrecut: zi < ziAzi,
                estePrezent: zi == ziAzi,
                esteViitor: esteViitor,
                areAbatere: areAbatere
            )
        }
    }

    static func intervalIstoric(
        stare: StareObiceiuri,
        progresie: RaportProgresie,
        azi: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> ClosedRange<Date> {
        let dateObiceiuri = stare.obiceiuri.map { calendar.startOfDay(for: $0.dataCrearii) }
        let dateEvenimente = progresie.istoricZilnic.map { calendar.startOfDay(for: $0.zi) }
        let inceput = (dateObiceiuri + dateEvenimente).min()
            ?? calendar.date(byAdding: .day, value: -6, to: azi)
            ?? azi
        let sfarsit = calendar.date(byAdding: .day, value: 30, to: calendar.startOfDay(for: azi)) ?? azi
        return inceput...sfarsit
    }

    private static func pozitii(
        pentru iduri: [UUID],
        defaults: UserDefaults
    ) -> [UUID: PozitieLume3D] {
        var salvate = defaults.data(forKey: cheiePozitii)
            .flatMap { try? JSONDecoder().decode([String: PozitieLume3D].self, from: $0) } ?? [:]
        let iduriCurente = Set(iduri.map(\.uuidString))
        salvate = salvate.filter { iduriCurente.contains($0.key) }
        var ocupate = Array(salvate.values)

        for id in iduri where salvate[id.uuidString] == nil {
            var index = ocupate.count
            var candidat: PozitieLume3D
            repeat {
                let unghi = Float(index) * 2.3999632
                let raza = 1.15 + 0.78 * sqrt(Float(index))
                candidat = PozitieLume3D(x: cos(unghi) * raza, z: sin(unghi) * raza)
                index += 1
            } while ocupate.contains(where: { distanta($0, candidat) < 1.18 })
            salvate[id.uuidString] = candidat
            ocupate.append(candidat)
        }

        if let date = try? JSONEncoder().encode(salvate) {
            defaults.set(date, forKey: cheiePozitii)
        }

        return Dictionary(uniqueKeysWithValues: iduri.compactMap { id in
            salvate[id.uuidString].map { (id, $0) }
        })
    }

    private static func distanta(_ primul: PozitieLume3D, _ alDoilea: PozitieLume3D) -> Float {
        let x = primul.x - alDoilea.x
        let z = primul.z - alDoilea.z
        return sqrt(x * x + z * z)
    }

    private static func tipCladire(pentru obicei: Obicei) -> TipCladireLume3D {
        let nume = obicei.nume.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        if ["apa", "hidr", "bea"].contains(where: nume.contains) { return .fantana }
        if ["cit", "lect", "invata", "stud"].contains(where: nume.contains) { return .biblioteca }
        if ["misc", "sport", "alerg", "antren"].contains(where: nume.contains) { return .atelier }
        if ["medit", "respir", "jurnal", "rugaci"].contains(where: nume.contains) { return .sanctuar }
        if ["gradin", "plante", "creat", "desen"].contains(where: nume.contains) { return .gradina }

        switch obicei.categorie {
        case .activitateFizica: return .atelier
        case .invatare: return .biblioteca
        case .disciplina: return .sanctuar
        case .sanatate: return .fantana
        case .creativitate: return .gradina
        case nil: return .casa
        }
    }

    private static func obiectivSaptamanal(pentru frecventa: FrecventaObicei) -> Int {
        switch frecventa {
        case .zilnica: 7
        case let .saptamanala(sesiuniTinta): max(1, min(7, sesiuniTinta))
        }
    }

    private static func nivelSaptamanal(
        pentru obicei: Obicei,
        completari: Set<Date>,
        data: Date,
        calendar: Calendar,
        tinta: Int
    ) -> Int {
        guard let intervalCurent = calendar.dateInterval(of: .weekOfYear, for: data) else { return 0 }
        let numarCurent = completari.filter { $0 >= intervalCurent.start && $0 <= data }.count
        guard numarCurent >= tinta else { return 0 }

        var nivel = 1
        var interval = intervalCurent
        while nivel < 3,
              let inceput = calendar.date(byAdding: .weekOfYear, value: -1, to: interval.start),
              let anterior = calendar.dateInterval(of: .weekOfYear, for: inceput) {
            if calendar.startOfDay(for: anterior.end) < calendar.startOfDay(for: obicei.dataCrearii) { break }
            let numar = completari.filter { $0 >= anterior.start && $0 < interval.start }.count
            guard numar >= tinta else { break }
            nivel += 1
            interval = anterior
        }
        return nivel
    }

    private static func areTargetNerespectat(
        in zi: Date,
        obiceiuri: [Obicei],
        completari: [UUID: Set<Date>],
        azi: Date,
        calendar: Calendar
    ) -> Bool {
        for obicei in obiceiuri where calendar.startOfDay(for: obicei.dataCrearii) <= zi {
            switch obicei.frecventa {
            case .zilnica:
                if zi < azi && completari[obicei.id, default: []].contains(zi) == false { return true }
            case let .saptamanala(sesiuniTinta):
                guard let interval = calendar.dateInterval(of: .weekOfYear, for: zi),
                      let ultimaZi = calendar.date(byAdding: .day, value: -1, to: interval.end),
                      calendar.isDate(zi, inSameDayAs: ultimaZi), zi < azi else { continue }
                let numar = completari[obicei.id, default: []].filter { $0 >= interval.start && $0 < interval.end }.count
                if numar < sesiuniTinta { return true }
            }
        }
        return false
    }
}
