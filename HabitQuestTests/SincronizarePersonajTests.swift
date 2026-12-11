import XCTest
@testable import HabitQuest

final class SincronizarePersonajTests: XCTestCase {
    func testCodificaPatchPartialFaraSaIncludeCampuriNeschimbate() throws {
        var personaj = Personaj(nume: "Aventurier nou")
        personaj.aspect.culoarePrincipalaPar = CodCuloare(hex: "5A3421")

        let patch = PatchPersonajSincronizare(
            personaj: personaj,
            campuri: [.nume, .aspect]
        )
        let obiect = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(patch)) as? [String: Any]
        )
        let appearance = try XCTUnwrap(obiect["appearance"] as? [String: Any])

        XCTAssertEqual(obiect["display_name"] as? String, "Aventurier nou")
        XCTAssertNil(obiect["character_class"])
        XCTAssertNil(obiect["palette"])
        XCTAssertNil(appearance["trasaturi"])
        XCTAssertNotNil(appearance["aspect"])
    }

    func testImbinaSchimbariLocaleSiCloudPeCampuriIndependente() {
        let baza = Personaj()
        var local = baza
        local.nume = "Erou local"
        var cloud = baza
        cloud.paleta.primara = CodCuloare(hex: "AABBCC")

        let rezultat = MaparePersonajSincronizare.imbina(
            local: local,
            confirmat: baza,
            cloud: cloud,
            coduriDetinute: ["corp_aventurier"],
            sloturiCatalog: ["corp_aventurier": "corp"]
        )

        XCTAssertEqual(rezultat.personaj.nume, "Erou local")
        XCTAssertEqual(rezultat.personaj.paleta.primara.hex, "AABBCC")
        XCTAssertEqual(rezultat.campuriDeTrimis, [.nume])
        XCTAssertTrue(rezultat.conflicte.isEmpty)
    }

    func testRaporteazaConflictCandAcelasiCampEsteSchimbatDiferit() {
        let baza = Personaj()
        var local = baza
        local.nume = "Nume local"
        var cloud = baza
        cloud.nume = "Nume cloud"

        let rezultat = MaparePersonajSincronizare.imbina(
            local: local,
            confirmat: baza,
            cloud: cloud,
            coduriDetinute: ["corp_aventurier"],
            sloturiCatalog: ["corp_aventurier": "corp"]
        )

        XCTAssertEqual(rezultat.personaj.nume, "Nume local")
        XCTAssertEqual(rezultat.conflicte, ["character:nume"])
        XCTAssertTrue(rezultat.campuriDeTrimis.isEmpty)
    }

    func testSincronizeazaEchipamentDoarCandInventarulSiSlotulSuntAutorizate() {
        let baza = Personaj()
        var local = baza
        local.echipament.obiecteEchipate.append(
            ObiectEchipat(slot: .armaPrincipala, identificatorObiect: "sabie_fier")
        )

        let rezultat = MaparePersonajSincronizare.imbina(
            local: local,
            confirmat: baza,
            cloud: baza,
            coduriDetinute: ["corp_aventurier", "sabie_fier"],
            sloturiCatalog: ["corp_aventurier": "corp", "sabie_fier": "armaPrincipala"]
        )

        XCTAssertEqual(rezultat.sloturiDeTrimis, [.armaPrincipala])
        XCTAssertTrue(rezultat.echipamenteIncompatibile.isEmpty)

        var localInvalid = baza
        localInvalid.echipament.obiecteEchipate.append(
            ObiectEchipat(slot: .armura, identificatorObiect: "sabie_fier")
        )
        let incompatibil = MaparePersonajSincronizare.imbina(
            local: localInvalid,
            confirmat: baza,
            cloud: baza,
            coduriDetinute: ["corp_aventurier", "sabie_fier"],
            sloturiCatalog: ["corp_aventurier": "corp", "sabie_fier": "armaPrincipala"]
        )
        XCTAssertTrue(incompatibil.sloturiDeTrimis.isEmpty)
        XCTAssertTrue(incompatibil.echipamenteIncompatibile.contains("armura:sabie_fier"))
    }

    func testConflictulDeEchipamentPastreazaSchimbareaLocalaPanaLaRezolvare() {
        let baza = Personaj()
        var local = baza
        local.echipament.obiecteEchipate.append(
            ObiectEchipat(slot: .armaPrincipala, identificatorObiect: "sabie_fier")
        )
        var cloud = baza
        cloud.echipament.obiecteEchipate.append(
            ObiectEchipat(slot: .armaPrincipala, identificatorObiect: "sabie_bronz")
        )

        let rezultat = MaparePersonajSincronizare.imbina(
            local: local,
            confirmat: baza,
            cloud: cloud,
            coduriDetinute: ["sabie_fier", "sabie_bronz"],
            sloturiCatalog: [
                "sabie_fier": "armaPrincipala",
                "sabie_bronz": "armaPrincipala"
            ]
        )

        XCTAssertEqual(
            rezultat.personaj.echipament.obiect(in: .armaPrincipala)?.identificatorObiect,
            "sabie_fier"
        )
        XCTAssertEqual(
            rezultat.baza.echipament.obiect(in: .armaPrincipala)?.identificatorObiect,
            "sabie_bronz"
        )
        XCTAssertEqual(rezultat.conflicte, ["equipment:armaPrincipala"])
    }

    func testPastreazaEchipamentLocalCareNuEsteInInventarulAutorizat() {
        let baza = Personaj()
        var local = baza
        local.echipament.obiecteEchipate.append(
            ObiectEchipat(slot: .armaPrincipala, identificatorObiect: "sabie_bronz")
        )

        let rezultat = MaparePersonajSincronizare.imbina(
            local: local,
            confirmat: baza,
            cloud: baza,
            coduriDetinute: ["corp_aventurier"],
            sloturiCatalog: [
                "corp_aventurier": "corp",
                "sabie_bronz": "armaPrincipala"
            ]
        )

        XCTAssertEqual(
            rezultat.personaj.echipament.obiect(in: .armaPrincipala)?.identificatorObiect,
            "sabie_bronz"
        )
        XCTAssertTrue(rezultat.sloturiDeTrimis.isEmpty)
        XCTAssertTrue(rezultat.echipamenteIncompatibile.contains("armaPrincipala:sabie_bronz"))
    }

    func testOutboxPastreazaPayloadurileSiCitesteJurnalulAnterior() throws {
        let identificator = UUID()
        let personaj = Personaj(nume: "Erou sincronizat")
        let operatii = [
            OperatieSincronizare(
                tip: "character",
                cheie: "a9000000-0000-4000-8000-000000000009",
                revizieDeBaza: 2,
                date: .personaj(PatchPersonajSincronizare(personaj: personaj, campuri: [.nume]))
            ),
            OperatieSincronizare(
                tip: "equipment",
                cheie: "armaPrincipala",
                revizieDeBaza: 4,
                date: .echipament(PatchEchipamentSincronizare(identificatorObiect: "sabie_fier", esteEchipat: true))
            )
        ]
        let lot = LotSincronizare(
            pOperationID: identificator,
            pOperations: operatii,
            functieRPC: "apply_profile_sync_batch"
        )
        var jurnal = JurnalSincronizare()
        jurnal.loturi = [lot]

        let numeDomeniu = "HabitQuestTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: numeDomeniu))
        defer { defaults.removePersistentDomain(forName: numeDomeniu) }
        jurnal.salveaza(in: defaults)

        let restaurat = JurnalSincronizare.incarca(din: defaults)
        XCTAssertEqual(restaurat.loturi.first?.pOperationID, identificator)
        XCTAssertEqual(restaurat.loturi.first?.functieRPC, "apply_profile_sync_batch")
        XCTAssertEqual(restaurat.loturi.first?.pOperations.count, 2)

        let jurnalAnterior = Data(
            #"{"reviziile":{"profile:a9000000-0000-4000-8000-000000000009":3},"loturi":[],"conflicte":[],"importLocalNecesara":false}"#.utf8
        )
        let migrat = try JSONDecoder().decode(JurnalSincronizare.self, from: jurnalAnterior)
        XCTAssertEqual(migrat.reviziile.values.first, 3)
        XCTAssertNil(migrat.personajConfirmat)
        XCTAssertTrue(migrat.echipamenteIncompatibile.isEmpty)
    }

    func testStocareaPersonajuluiRamaneSeparataIntreConturi() {
        let idA = UUID()
        let idB = UUID()
        let profilA = ProfilLocalHabitQuest.cont(idA)
        let profilB = ProfilLocalHabitQuest.cont(idB)
        defer {
            profilA.defaults.removePersistentDomain(forName: "com.alexpintilie.habitquest.profile.\(idA.uuidString.lowercased())")
            profilB.defaults.removePersistentDomain(forName: "com.alexpintilie.habitquest.profile.\(idB.uuidString.lowercased())")
        }

        StocarePersonaj.salveaza(Personaj(nume: "Personaj A"), in: profilA.defaults)
        XCTAssertEqual(StocarePersonaj.incarca(din: profilB.defaults), Personaj())
        StocarePersonaj.salveaza(Personaj(nume: "Personaj B"), in: profilB.defaults)

        XCTAssertEqual(StocarePersonaj.incarca(din: profilA.defaults).nume, "Personaj A")
        XCTAssertEqual(StocarePersonaj.incarca(din: profilB.defaults).nume, "Personaj B")
    }
}
