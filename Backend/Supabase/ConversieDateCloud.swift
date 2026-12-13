import Foundation
import MotorObiceiuri

struct DateCloud {
    let stare: StareObiceiuri
    let reviziile: [String: Int64]
    let areDateAplicatie: Bool
    let preferinte: PreferinteProfil
    let personaj: Personaj?
    let coduriDetinute: Set<String>
    let sloturiCatalog: [String: String]

    init(
        obiceiuri: [RandObiceiRemote],
        completari: [RandCompletareRemote],
        instantanee: [RandInstantaneuRemote],
        intrari: [RandIntrareInstantaneuRemote],
        cladiri: [RandCladireRemote],
        profiluri: [RandProfilRemote],
        preferinte profilPreferinte: [RandPreferinteRemote],
        personaje: [RandPersonajRemote],
        echipamente: [RandEchipamentRemote],
        inventar: [RandInventarCosmeticRemote],
        catalog: [RandCatalogCosmeticRemote],
        utilizatorID: UUID
    ) throws {
        var revizii: [String: Int64] = [:]
        let cheieProfil = utilizatorID.uuidString.lowercased()
        if let profil = profiluri.first {
            revizii[cheieRevizie(tip: "profile", cheie: cheieProfil)] = profil.revizie
        }
        if let rand = profilPreferinte.first {
            revizii[cheieRevizie(tip: "preferences", cheie: cheieProfil)] = rand.revizie
        }
        preferinte = try PreferinteProfil(
            nume: profiluri.first?.numeAfisat ?? "",
            preferinte: profilPreferinte.first
        )

        coduriDetinute = Set(inventar.map(\.identificatorObiect))
        sloturiCatalog = Dictionary(uniqueKeysWithValues: catalog.map {
            ($0.identificatorObiect, $0.slot)
        })

        if let randPersonaj = personaje.first {
            let personajImplicit = Personaj()
            var echipament = ConfiguratieEchipament.initiala
            for rand in echipamente {
                guard let slot = SlotEchipament(rawValue: rand.slot) else {
                    throw EroareConversieSincronizare.dateInvalide
                }
                revizii[cheieRevizie(tip: "equipment", cheie: slot.rawValue)] = rand.revizie
                guard rand.stersLa == nil, let identificator = rand.identificatorObiect else { continue }
                echipament.obiecteEchipate.removeAll { $0.slot == slot }
                echipament.obiecteEchipate.append(
                    ObiectEchipat(slot: slot, identificatorObiect: identificator)
                )
            }
            let aparitie = randPersonaj.appearance
            let clasa = try parseazaEnum(randPersonaj.clasa, transformare: ClasaPersonaj.init(rawValue:))
            let gen = try parseazaEnum(randPersonaj.gen, transformare: GenPersonaj.init(rawValue:))
            personaj = Personaj(
                id: aparitie?.identificator ?? Personaj.idPrincipal,
                nume: randPersonaj.nume ?? personajImplicit.nume,
                clasa: clasa ?? personajImplicit.clasa,
                gen: gen ?? personajImplicit.gen,
                trasaturi: aparitie?.trasaturi ?? personajImplicit.trasaturi,
                paleta: randPersonaj.palette ?? personajImplicit.paleta,
                aspect: aparitie?.aspect ?? personajImplicit.aspect,
                echipament: echipament
            )
            revizii[cheieRevizie(tip: "character", cheie: cheieProfil)] = randPersonaj.revizie
        } else {
            personaj = nil
            for rand in echipamente {
                guard let slot = SlotEchipament(rawValue: rand.slot) else {
                    throw EroareConversieSincronizare.dateInvalide
                }
                revizii[cheieRevizie(tip: "equipment", cheie: slot.rawValue)] = rand.revizie
            }
        }
        let modeleObiceiuri = try obiceiuri.compactMap { rand -> Obicei? in
            revizii[cheieRevizie(tip: "habit", cheie: rand.id.uuidString)] = rand.revizie
            guard rand.stersLa == nil else { return nil }
            guard let tip = TipObicei(rawValue: rand.tip),
                  let unitate = UnitateObiectiv(rawValue: rand.unitate),
                  let dataCrearii = parseazaData(rand.dataCrearii),
                  let frecventa = try parseazaFrecventa(rand.frecventa, tinta: rand.tintaSaptamanala)
            else { throw EroareConversieSincronizare.dateInvalide }
            let dificultate = try parseazaEnum(rand.dificultate, transformare: DificultateObicei.init(rawValue:))
            let categorie = try parseazaEnum(rand.categorie, transformare: CategorieObicei.init(rawValue:))

            return Obicei(
                id: rand.id,
                nume: rand.nume,
                tip: tip,
                dificultate: dificultate,
                categorie: categorie,
                obiectiv: rand.obiectiv,
                unitate: unitate,
                frecventa: frecventa,
                dataCrearii: dataCrearii,
                esteActiv: rand.arhivatLa == nil
            )
        }
        let idObiceiuriActive = Set(modeleObiceiuri.map(\.id))

        var modeleCompletari: [CompletareObicei] = []
        var evitariRemote: [(UUID, ZiCalendaristica)] = []
        for rand in completari {
            let zi = try parseazaZi(rand.zi)
            let cheie = "\(rand.obiceiID.uuidString):\(rand.zi)"
            revizii[cheieRevizie(tip: "completion", cheie: cheie)] = rand.revizie
            guard rand.stearsaLa == nil else { continue }
            switch rand.rezultat {
            case "completed":
                modeleCompletari.append(CompletareObicei(obiceiID: rand.obiceiID, zi: zi))
            case "avoided":
                evitariRemote.append((rand.obiceiID, zi))
            default:
                throw EroareConversieSincronizare.dateInvalide
            }
        }

        let intrariDupaInstantaneu = Dictionary(grouping: intrari, by: \.idInstantaneu)
        let modeleInstantanee = try instantanee.compactMap { rand -> InstantaneuZi? in
            revizii[cheieRevizie(tip: "snapshot", cheie: rand.zi)] = rand.revizie
            guard rand.stersLa == nil else { return nil }
            let zi = try parseazaZi(rand.zi)
            let intrariModel = try (intrariDupaInstantaneu[rand.id] ?? []).map { randIntrare -> IntrareInstantaneuZi in
                guard let rezultat = RezultatObiceiZi(rawValue: randIntrare.rezultat) else {
                    throw EroareConversieSincronizare.dateInvalide
                }
                return IntrareInstantaneuZi(
                    obiceiID: randIntrare.obiceiID,
                    nume: randIntrare.nume,
                    tip: try parseazaEnum(randIntrare.tip, transformare: TipObicei.init(rawValue:)),
                    obiectiv: randIntrare.obiectiv,
                    unitate: try parseazaEnum(randIntrare.unitate, transformare: UnitateObiectiv.init(rawValue:)),
                    frecventa: try parseazaFrecventa(randIntrare.frecventa, tinta: randIntrare.tintaSaptamanala),
                    rezultat: rezultat,
                    rezultatSaptamanal: try parseazaEnum(randIntrare.rezultatSaptamanal, transformare: RezultatObiceiZi.init(rawValue:))
                )
            }
            return InstantaneuZi(zi: zi, intrari: intrariModel, esteFinalizat: rand.esteFinalizat)
        }

        let modeleCladiri = try cladiri.compactMap { rand -> PozitieCladireObicei? in
            revizii[cheieRevizie(tip: "building", cheie: rand.obiceiID.uuidString)] = rand.revizie
            guard idObiceiuriActive.contains(rand.obiceiID) else { return nil }
            guard let tip = TipCladireObicei(rawValue: rand.tip) else {
                throw EroareConversieSincronizare.dateInvalide
            }
            return PozitieCladireObicei(obiceiID: rand.obiceiID, x: rand.x, y: rand.y, tipCladire: tip)
        }

        for (obiceiID, zi) in evitariRemote {
            guard let obicei = modeleObiceiuri.first(where: { $0.id == obiceiID && $0.tip == .negativ }),
                  let index = modeleInstantanee.firstIndex(where: { $0.zi == zi }),
                  modeleInstantanee[index].intrari.contains(where: { $0.obiceiID == obicei.id && $0.rezultat == .evitat })
            else { throw EroareConversieSincronizare.dateInvalide }
        }

        stare = StareObiceiuri(
            obiceiuri: modeleObiceiuri,
            completari: modeleCompletari,
            instantaneeZilnice: modeleInstantanee,
            pozitiiCladiri: modeleCladiri
        )
        reviziile = revizii
        areDateAplicatie = !obiceiuri.isEmpty || !completari.isEmpty || !instantanee.isEmpty || !intrari.isEmpty || !cladiri.isEmpty
    }
}

enum EroareConversieSincronizare: Error { case dateInvalide }

private func parseazaEnum<T>(_ valoare: String?, transformare: (String) -> T?) throws -> T? {
    guard let valoare else { return nil }
    guard let rezultat = transformare(valoare) else {
        throw EroareConversieSincronizare.dateInvalide
    }
    return rezultat
}

func parseazaFrecventa(_ frecventa: String?, tinta: Int?) throws -> FrecventaObicei? {
    guard let frecventa else {
        guard tinta == nil else { throw EroareConversieSincronizare.dateInvalide }
        return nil
    }
    switch frecventa {
    case "zilnica":
        guard tinta == nil else { throw EroareConversieSincronizare.dateInvalide }
        return .zilnica
    case "saptamanala":
        guard let tinta, (1...7).contains(tinta) else { throw EroareConversieSincronizare.dateInvalide }
        return .saptamanala(sesiuniTinta: tinta)
    default:
        throw EroareConversieSincronizare.dateInvalide
    }
}

func cheieRevizie(tip: String, cheie: String) -> String { "\(tip):\(cheie)" }

func dateaza(_ zi: ZiCalendaristica) -> String {
    String(format: "%04d-%02d-%02d", zi.an, zi.luna, zi.zi)
}

func parseazaZi(_ valoare: String) throws -> ZiCalendaristica {
    let parti = valoare.split(separator: "-").compactMap { Int($0) }
    guard parti.count == 3 else { throw EroareConversieSincronizare.dateInvalide }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    var componente = DateComponents()
    componente.era = 1
    componente.year = parti[0]
    componente.month = parti[1]
    componente.day = parti[2]
    guard let data = calendar.date(from: componente) else {
        throw EroareConversieSincronizare.dateInvalide
    }
    return ZiCalendaristica(data: data, calendar: calendar)
}

func parseazaData(_ valoare: String) -> Date? {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.date(from: valoare) ?? {
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: valoare)
    }()
}

func serializeazaData(_ valoare: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.string(from: valoare)
}
