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
    case arena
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
    var esteNecunoscuta = false
    var faraObiective = false
    var ramificariPrevizualizare = 0

    var id: Date { data }
}

enum ModScenaLume3D: Equatable {
    case sat
    case journey
}

enum RegiuneSat: String, CaseIterable, Identifiable, Equatable {
    case pajiste
    case podis

    var id: String { rawValue }
    var nume: String {
        switch self {
        case .pajiste: "Pajiștea luminoasă"
        case .podis: "Ținutul de piatră"
        }
    }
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
    var regiuneSat: RegiuneSat = .pajiste
    var idConstructieSelectata: UUID?

    var razaSatului: Float {
        let distantaMaxima = cladiri.map { pozitie in
            sqrt(pozitie.pozitie.x * pozitie.pozitie.x + pozitie.pozitie.z * pozitie.pozitie.z)
        }.max() ?? 0
        return max(3.2, distantaMaxima + 1.8)
    }
}

enum ConstructorLume3D {
    static func cladiri(
        din stare: StareObiceiuri,
        la data: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [CladireLume3D] {
        let obiceiuri = stare.obiceiuri
            .filter { $0.tip == .pozitiv && $0.esteActiv }
            .sorted { $0.id.uuidString < $1.id.uuidString }
        let pozitii = Dictionary(uniqueKeysWithValues: stare.pozitiiCladiri.map { ($0.obiceiID, $0) })
        let extindere = Float(max(5.5, 5.5 * sqrt(Double(max(6, obiceiuri.count)) / 6)))
        let azi = calendar.startOfDay(for: data)

        return obiceiuri.enumerated().map { index, obicei in
            let pozitieSalvata = pozitii[obicei.id]
            let coordonate = pozitieSalvata.map { (x: $0.x, y: $0.y) } ?? pozitieDeterminista(index)
            let pozitie = PozitieLume3D(
                x: Float(coordonate.x - 0.5) * extindere,
                z: Float(coordonate.y - 0.5) * extindere * 0.82
            )
            let completari = Set(stare.completari
                .filter { $0.obiceiID == obicei.id }
                .compactMap { $0.zi.data(in: calendar) }
                .map { calendar.startOfDay(for: $0) })
            let intervalSaptamana = calendar.dateInterval(of: .weekOfYear, for: azi)
            let inceputSaptamana = intervalSaptamana?.start ?? calendar.date(byAdding: .day, value: -6, to: azi) ?? azi
            let numarSaptamana = completari.filter { $0 >= inceputSaptamana && $0 <= azi }.count
            let tinta = obiectivSaptamanal(pentru: obicei.frecventa)
            let progres = MotorProgresObicei.calculeaza(pentru: obicei, in: stare, la: azi, calendar: calendar)

            return CladireLume3D(
                id: obicei.id,
                nume: obicei.nume,
                tip: tipCladire(pentru: obicei, pozitie: pozitieSalvata),
                pozitie: pozitie,
                completariSaptamana: numarSaptamana,
                obiectivSaptamana: tinta,
                nivel: progres.nivelCladire,
                esteActiva: true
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

    private static func pozitieDeterminista(_ index: Int) -> (x: Double, y: Double) {
        let unghi = Double(index) * 2.399963229728653
        let raza = min(0.32, 0.13 + sqrt(Double(index + 1)) * 0.055)
        return (0.5 + cos(unghi) * raza, 0.5 + sin(unghi) * raza * 0.62)
    }

    private static func tipCladire(pentru obicei: Obicei, pozitie: PozitieCladireObicei?) -> TipCladireLume3D {
        switch pozitie?.tipCladire ?? .recomandat(pentru: obicei.categorie) {
        case .arena: .arena
        case .biblioteca: .biblioteca
        case .sanctuar: .sanctuar
        case .fantana: .fantana
        case .atelier: .atelier
        case .locuinta: .casa
        }
    }

    private static func obiectivSaptamanal(pentru frecventa: FrecventaObicei) -> Int {
        switch frecventa {
        case .zilnica: 7
        case let .saptamanala(sesiuniTinta): max(1, min(7, sesiuniTinta))
        }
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
