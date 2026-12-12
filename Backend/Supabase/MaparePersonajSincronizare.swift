import Foundation

enum CampPersonajSincronizabil: String, CaseIterable, Codable, Hashable {
    case nume
    case clasa
    case gen
    case trasaturi
    case paleta
    case aspect
}

struct AspectPersonajSincronizare: Codable, Equatable {
    var identificator: String?
    var trasaturi: TrasaturiPersonaj?
    var aspect: AspectPersonaj?

    enum CodingKeys: String, CodingKey {
        case identificator = "id"
        case trasaturi
        case aspect
    }
}

struct PatchPersonajSincronizare: Codable, Equatable {
    var nume: String?
    var clasa: ClasaPersonaj?
    var gen: GenPersonaj?
    var appearance: AspectPersonajSincronizare?
    var palette: PaletaPersonaj?

    enum CodingKeys: String, CodingKey {
        case nume = "display_name"
        case clasa = "character_class"
        case gen = "gender"
        case appearance
        case palette
    }

    init(personaj: Personaj, campuri: Set<CampPersonajSincronizabil>) {
        nume = campuri.contains(.nume) ? personaj.nume : nil
        clasa = campuri.contains(.clasa) ? personaj.clasa : nil
        gen = campuri.contains(.gen) ? personaj.gen : nil
        palette = campuri.contains(.paleta) ? personaj.paleta : nil

        let appearance = AspectPersonajSincronizare(
            identificator: campuri.contains(.trasaturi) || campuri.contains(.aspect) ? personaj.id : nil,
            trasaturi: campuri.contains(.trasaturi) ? personaj.trasaturi : nil,
            aspect: campuri.contains(.aspect) ? personaj.aspect : nil
        )
        self.appearance = appearance.identificator != nil || appearance.trasaturi != nil || appearance.aspect != nil
            ? appearance
            : nil
    }
}

struct PatchEchipamentSincronizare: Codable, Equatable {
    var identificatorObiect: String?
    var esteEchipat: Bool

    enum CodingKeys: String, CodingKey {
        case identificatorObiect = "item_code"
        case esteEchipat = "equipped"
    }

    init(identificatorObiect: String?, esteEchipat: Bool) {
        self.identificatorObiect = identificatorObiect
        self.esteEchipat = esteEchipat
    }
}

struct RezultatImbinarePersonaj {
    let personaj: Personaj
    let baza: Personaj
    let campuriDeTrimis: Set<CampPersonajSincronizabil>
    let sloturiDeTrimis: Set<SlotEchipament>
    let conflicte: Set<String>
    let echipamenteIncompatibile: Set<String>
}

enum MaparePersonajSincronizare {
    static func copiaza(
        _ camp: CampPersonajSincronizabil,
        din sursa: Personaj,
        in destinatie: inout Personaj
    ) {
        switch camp {
        case .nume: destinatie.nume = sursa.nume
        case .clasa: destinatie.clasa = sursa.clasa
        case .gen: destinatie.gen = sursa.gen
        case .trasaturi: destinatie.trasaturi = sursa.trasaturi
        case .paleta: destinatie.paleta = sursa.paleta
        case .aspect: destinatie.aspect = sursa.aspect
        }
    }

    static func copiazaEchipament(
        din sursa: Personaj,
        slot: SlotEchipament,
        in destinatie: inout Personaj
    ) {
        seteazaEchipament(
            sursa.echipament.obiect(in: slot)?.identificatorObiect,
            pentru: slot,
            in: &destinatie
        )
    }

    static func imbina(
        local: Personaj,
        confirmat: Personaj,
        cloud: Personaj,
        coduriDetinute: Set<String>,
        sloturiCatalog: [String: String]
    ) -> RezultatImbinarePersonaj {
        var rezultat = local
        var bazaNoua = cloud
        var campuriDeTrimis = Set<CampPersonajSincronizabil>()
        var sloturiDeTrimis = Set<SlotEchipament>()
        var conflicte = Set<String>()
        var echipamenteIncompatibile = Set<String>()

        func combina<T: Equatable>(
            _ camp: CampPersonajSincronizabil,
            _ valoareLocala: T,
            _ valoareConfirmata: T,
            _ valoareCloud: T,
            _ atribuieRezultat: (T) -> Void,
            _ atribuieBaza: (T) -> Void
        ) {
            let localSchimbat = valoareLocala != valoareConfirmata
            let cloudSchimbat = valoareCloud != valoareConfirmata

            if localSchimbat && cloudSchimbat && valoareLocala != valoareCloud {
                conflicte.insert("character:\(camp.rawValue)")
                atribuieRezultat(valoareLocala)
                atribuieBaza(valoareCloud)
                return
            }

            if localSchimbat && valoareLocala != valoareCloud {
                campuriDeTrimis.insert(camp)
                atribuieRezultat(valoareLocala)
                atribuieBaza(valoareLocala)
            } else {
                atribuieRezultat(valoareCloud)
                atribuieBaza(valoareCloud)
            }
        }

        combina(.nume, local.nume, confirmat.nume, cloud.nume, { rezultat.nume = $0 }, { bazaNoua.nume = $0 })
        combina(.clasa, local.clasa, confirmat.clasa, cloud.clasa, { rezultat.clasa = $0 }, { bazaNoua.clasa = $0 })
        combina(.gen, local.gen, confirmat.gen, cloud.gen, { rezultat.gen = $0 }, { bazaNoua.gen = $0 })
        combina(.trasaturi, local.trasaturi, confirmat.trasaturi, cloud.trasaturi, { rezultat.trasaturi = $0 }, { bazaNoua.trasaturi = $0 })
        combina(.paleta, local.paleta, confirmat.paleta, cloud.paleta, { rezultat.paleta = $0 }, { bazaNoua.paleta = $0 })
        combina(.aspect, local.aspect, confirmat.aspect, cloud.aspect, { rezultat.aspect = $0 }, { bazaNoua.aspect = $0 })

        for slot in SlotEchipament.allCases {
            let valoareLocala = local.echipament.obiect(in: slot)?.identificatorObiect
            let valoareConfirmata = confirmat.echipament.obiect(in: slot)?.identificatorObiect
            let valoareCloud = cloud.echipament.obiect(in: slot)?.identificatorObiect
            let localSchimbat = valoareLocala != valoareConfirmata
            let cloudSchimbat = valoareCloud != valoareConfirmata

            if localSchimbat && cloudSchimbat && valoareLocala != valoareCloud {
                conflicte.insert("equipment:\(slot.rawValue)")
                seteazaEchipament(valoareLocala, pentru: slot, in: &rezultat)
                seteazaEchipament(valoareCloud, pentru: slot, in: &bazaNoua)
            } else if localSchimbat {
                seteazaEchipament(valoareLocala, pentru: slot, in: &rezultat)
                if valoareLocala != valoareCloud {
                    if esteDetinut(valoareLocala, pentru: slot, coduriDetinute: coduriDetinute, sloturiCatalog: sloturiCatalog) {
                        sloturiDeTrimis.insert(slot)
                        seteazaEchipament(valoareLocala, pentru: slot, in: &bazaNoua)
                    } else {
                        echipamenteIncompatibile.insert("\(slot.rawValue):\(valoareLocala ?? "gol")")
                        seteazaEchipament(valoareCloud, pentru: slot, in: &bazaNoua)
                    }
                } else {
                    seteazaEchipament(valoareCloud, pentru: slot, in: &bazaNoua)
                }
            } else {
                seteazaEchipament(valoareCloud, pentru: slot, in: &rezultat)
                seteazaEchipament(valoareCloud, pentru: slot, in: &bazaNoua)
            }
        }

        return RezultatImbinarePersonaj(
            personaj: rezultat,
            baza: bazaNoua,
            campuriDeTrimis: campuriDeTrimis,
            sloturiDeTrimis: sloturiDeTrimis,
            conflicte: conflicte,
            echipamenteIncompatibile: echipamenteIncompatibile
        )
    }

    static func pastreazaEchipamenteLocaleNedetinute(
        din local: Personaj,
        peste cloud: Personaj,
        coduriDetinute: Set<String>,
        sloturiCatalog: [String: String]
    ) -> Personaj {
        var rezultat = cloud
        for slot in SlotEchipament.allCases {
            let identificator = local.echipament.obiect(in: slot)?.identificatorObiect
            guard identificator != cloud.echipament.obiect(in: slot)?.identificatorObiect,
                  !esteDetinut(identificator, pentru: slot, coduriDetinute: coduriDetinute, sloturiCatalog: sloturiCatalog)
            else { continue }
            seteazaEchipament(identificator, pentru: slot, in: &rezultat)
        }
        return rezultat
    }

    private static func esteDetinut(
        _ identificator: String?,
        pentru slot: SlotEchipament,
        coduriDetinute: Set<String>,
        sloturiCatalog: [String: String]
    ) -> Bool {
        guard let identificator else { return true }
        return coduriDetinute.contains(identificator)
            && sloturiCatalog[identificator] == slot.rawValue
    }

    private static func seteazaEchipament(
        _ identificator: String?,
        pentru slot: SlotEchipament,
        in personaj: inout Personaj
    ) {
        personaj.echipament.obiecteEchipate.removeAll { $0.slot == slot }
        if let identificator {
            personaj.echipament.obiecteEchipate.append(
                ObiectEchipat(slot: slot, identificatorObiect: identificator)
            )
        }
        personaj.echipament = personaj.echipament.normalizata
    }
}
