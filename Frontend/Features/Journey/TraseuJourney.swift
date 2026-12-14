import MotorObiceiuri
import SwiftUI

enum StareZiJourney: String, Equatable {
    case prezent
    case viitor
    case succes
    case progres
    case abatere
    case faraObiective
    case necunoscuta

    var titlu: String {
        switch self {
        case .prezent: "Ziua de azi"
        case .viitor: "Previzualizare · neconfirmată"
        case .succes: "Obiective încheiate cu succes"
        case .progres: "Progres înregistrat"
        case .abatere: "Abatere înregistrată"
        case .faraObiective: "Fără obiective aplicabile"
        case .necunoscuta: "Fără rezultat păstrat"
        }
    }

    var simbol: String {
        switch self {
        case .prezent: "location.fill"
        case .viitor: "sparkle"
        case .succes: "checkmark.circle.fill"
        case .progres: "circle.lefthalf.filled"
        case .abatere: "arrow.uturn.backward.circle.fill"
        case .faraObiective: "minus.circle"
        case .necunoscuta: "questionmark.circle"
        }
    }
}

struct ZiJourney: Identifiable, Equatable {
    let data: Date
    let stare: StareZiJourney
    let instantaneu: InstantaneuZi?
    let reusite: Int
    let ratate: Int
    let aplicabile: Int
    let ramificariPrevizualizare: Int

    var id: String { String(Int(data.timeIntervalSince1970)) }
}

/// Adaptează exclusiv datele persistate de Habit Engine la semantica nodurilor Journey.
/// Nu deduce eșecuri din zile fără snapshot și nu tratează rezultatele săptămânale ca zilnice.
enum PlanificatorJourney {
    static func construieste(
        din stare: StareObiceiuri,
        azi: Date,
        zileViitoare: Int = 14,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ZiJourney] {
        let ziAzi = calendar.startOfDay(for: azi)
        let datePersistate = stare.instantaneeZilnice.compactMap { $0.zi.data(in: calendar) }
        let dateCompletari = stare.completari.compactMap { $0.zi.data(in: calendar) }
        let dateCrearii = stare.obiceiuri.map { calendar.startOfDay(for: $0.dataCrearii) }
        let inceput = (datePersistate + dateCompletari + dateCrearii).map(calendar.startOfDay(for:)).min() ?? ziAzi
        let zileTrecute = max(0, calendar.dateComponents([.day], from: inceput, to: ziAzi).day ?? 0)
        let total = zileTrecute + max(0, zileViitoare)

        let instantanee = stare.instantaneeZilnice.reduce(into: [Date: InstantaneuZi]()) { rezultat, instantaneu in
            guard let data = instantaneu.zi.data(in: calendar) else { return }
            rezultat[calendar.startOfDay(for: data)] = instantaneu
        }
        var completari: [Date: Set<UUID>] = [:]
        for completare in stare.completari {
            guard let data = completare.zi.data(in: calendar) else { continue }
            completari[calendar.startOfDay(for: data), default: []].insert(completare.obiceiID)
        }
        let obiceiuri = stare.obiceiuri.reduce(into: [UUID: Obicei]()) { rezultat, obicei in
            rezultat[obicei.id] = obicei
        }
        let existaAbatereAnterioara = stare.instantaneeZilnice.contains { instantaneu in
            instantaneu.intrari.contains { intrare in
                let tip = intrare.tip ?? obiceiuri[intrare.obiceiID]?.tip
                return tip == .negativ
                    && obiceiuri[intrare.obiceiID]?.esteActiv == true
                    && intrare.rezultat == .abatere
            }
        }
        let existaObiceiNegativ = stare.obiceiuri.contains { $0.tip == .negativ && $0.esteActiv }

        return (0...total).compactMap { index in
            guard let data = calendar.date(byAdding: .day, value: index, to: inceput) else { return nil }
            let zi = calendar.startOfDay(for: data)
            let esteViitor = zi > ziAzi
            let instantaneu = instantanee[zi]
            let completariAleZilei = completari[zi, default: []]
            let rezumat = rezumatZi(
                instantaneu: instantaneu,
                completari: completariAleZilei,
                obiceiuri: obiceiuri,
                esteFinalizat: instantaneu?.esteFinalizat ?? false,
                existaObiectiv: stare.obiceiuri.contains { calendar.startOfDay(for: $0.dataCrearii) <= zi }
            )

            let status: StareZiJourney
            if calendar.isDate(zi, inSameDayAs: ziAzi) {
                status = .prezent
            } else if esteViitor {
                status = .viitor
            } else {
                status = rezumat.stare
            }

            let primaZiViitoare = calendar.date(byAdding: .day, value: 1, to: ziAzi)
            let ramificari: Int
            if existaObiceiNegativ, zi == primaZiViitoare {
                ramificari = existaAbatereAnterioara ? 3 : 2
            } else {
                ramificari = 0
            }

            return ZiJourney(
                data: zi,
                stare: status,
                instantaneu: instantaneu,
                reusite: rezumat.reusite,
                ratate: rezumat.ratate,
                aplicabile: rezumat.aplicabile,
                ramificariPrevizualizare: ramificari
            )
        }
    }

    private static func rezumatZi(
        instantaneu: InstantaneuZi?,
        completari: Set<UUID>,
        obiceiuri: [UUID: Obicei],
        esteFinalizat: Bool,
        existaObiectiv: Bool
    ) -> (stare: StareZiJourney, reusite: Int, ratate: Int, aplicabile: Int) {
        var reusite = Set<UUID>()
        var ratate = Set<UUID>()
        var aplicabile = Set<UUID>()

        for intrare in instantaneu?.intrari ?? [] {
            let tip = intrare.tip ?? obiceiuri[intrare.obiceiID]?.tip
            guard let tip, intrare.rezultat != .pauza else { continue }
            let frecventa = intrare.frecventa ?? obiceiuri[intrare.obiceiID]?.frecventa
            let esteSaptamanal: Bool
            if case .saptamanala? = frecventa { esteSaptamanal = true } else { esteSaptamanal = false }

            if intrare.rezultatSaptamanal == .completat || intrare.rezultatSaptamanal == .ratat {
                aplicabile.insert(intrare.obiceiID)
            }

            switch (tip, intrare.rezultat) {
            case (.pozitiv, .completat), (.negativ, .evitat):
                aplicabile.insert(intrare.obiceiID)
                reusite.insert(intrare.obiceiID)
            case (.pozitiv, .ratat):
                if !esteSaptamanal {
                    aplicabile.insert(intrare.obiceiID)
                    ratate.insert(intrare.obiceiID)
                }
            case (.negativ, .abatere):
                aplicabile.insert(intrare.obiceiID)
                ratate.insert(intrare.obiceiID)
            default:
                if intrare.rezultat == .inAsteptare || intrare.rezultat == .necunoscut {
                    aplicabile.insert(intrare.obiceiID)
                }
            }
        }

        // În formatele istorice fără snapshot, o completare păstrată dovedește progresul,
        // dar nu dovedește că toate celelalte obiective au reușit.
        for id in completari where !reusite.contains(id) {
            aplicabile.insert(id)
            reusite.insert(id)
        }

        let stare: StareZiJourney
        if !ratate.isEmpty {
            stare = .abatere
        } else if !reusite.isEmpty {
            stare = esteFinalizat && aplicabile.count == reusite.count ? .succes : .progres
        } else if instantaneu?.intrari.isEmpty == true
            || (instantaneu?.intrari.allSatisfy { $0.rezultat == .pauza } == true)
            || (aplicabile.isEmpty && !existaObiectiv) {
            stare = .faraObiective
        } else {
            stare = .necunoscuta
        }

        return (stare, reusite.count, ratate.count, aplicabile.count)
    }
}

struct TraseuJourney: View {
    let zile: [ZiJourney]
    let ziSelectata: Date
    let personaj: Personaj
    let regiune: RegiuneSat
    let animatiiActive: Bool
    let esteActiva: Bool
    let selecteazaZiua: (Date) -> Void

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var configuratie: ConfiguratieScenaLume3D {
        let azi = Calendar.autoupdatingCurrent.startOfDay(for: .now)
        let noduri = zile.map { zi in
            NodJourneyLume3D(
                data: zi.data,
                completari: zi.reusite,
                esteTrecut: zi.data < azi,
                estePrezent: zi.stare == .prezent,
                esteViitor: zi.stare == .viitor,
                areAbatere: zi.stare == .abatere,
                esteNecunoscuta: zi.stare == .necunoscuta,
                faraObiective: zi.stare == .faraObiective,
                ramificariPrevizualizare: zi.ramificariPrevizualizare
            )
        }
        return ConfiguratieScenaLume3D(
            mod: .journey,
            cladiri: [],
            noduri: noduri,
            dataSelectata: ziSelectata,
            personaj: personaj,
            paleta: PaletaScenaLume3D(culori: culori),
            regiuneSat: regiune
        )
    }

    var body: some View {
        ScenaLumeRealityKit(
            configuratie: configuratie,
            esteActiva: esteActiva && scenePhase == .active,
            animatiiActive: animatiiActive && !reduceMotion,
            selecteazaZi: selecteazaZiua
        )
        .accessibilityHidden(true)
    }
}
