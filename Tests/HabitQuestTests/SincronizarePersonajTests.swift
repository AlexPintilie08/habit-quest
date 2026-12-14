import MotorObiceiuri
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

    func testOperatiilePastreazaContractulWireSupabase() throws {
        let id = try XCTUnwrap(UUID(uuidString: "A9000000-0000-4000-8000-000000000009"))
        let personaj = Personaj(nume: "Aventurier")
        let operatii: [(OperatieSincronizare, Set<String>)] = [
            (
                OperatieSincronizare(
                    tip: "habit", cheie: id.uuidString, revizieDeBaza: 2,
                    date: .obicei(ObiceiSyncPayload(
                        id: id, nume: "Citit", tip: "positive", dificultate: "mediu", categorie: "learning",
                        obiectiv: 15, unitate: "minute", frecventa: "zilnica", tintaSaptamanala: 5,
                        dataCrearii: "2026-12-01T10:00:00Z", arhivat: false, sters: false
                    ))
                ),
                ["id", "name", "habit_type", "difficulty", "category", "goal_value", "goal_unit", "frequency_type", "weekly_target", "created_at", "archived", "deleted"]
            ),
            (
                OperatieSincronizare(
                    tip: "completion", cheie: "\(id.uuidString):2026-12-12", revizieDeBaza: 3,
                    date: .completare(CompletareSyncPayload(
                        obiceiID: id, zi: "2026-12-12", rezultat: "completed",
                        dataCompletarii: "2026-12-12T10:00:00Z", stearsa: false
                    ))
                ),
                ["habit_id", "completed_on", "outcome", "completed_at", "deleted"]
            ),
            (
                OperatieSincronizare(
                    tip: "snapshot", cheie: "2026-12-12", revizieDeBaza: 4,
                    date: .instantaneu(InstantaneuSyncPayload(
                        zi: "2026-12-12", esteFinalizat: true,
                        intrari: [IntrareSyncPayload(
                            obiceiID: id, nume: "Citit", tip: "positive", obiectiv: 15, unitate: "minute",
                            frecventa: "zilnica", tintaSaptamanala: 5, rezultat: "completed",
                            rezultatSaptamanal: "onTrack"
                        )],
                        sters: false
                    ))
                ),
                ["snapshot_date", "is_finalized", "entries", "deleted"]
            ),
            (
                OperatieSincronizare(
                    tip: "building", cheie: id.uuidString, revizieDeBaza: 5,
                    date: .cladire(CladireSyncPayload(obiceiID: id, tip: "library", x: 0.25, y: 0.75))
                ),
                ["habit_id", "building_type", "position_x", "position_y"]
            ),
            (
                OperatieSincronizare(
                    tip: "profile", cheie: id.uuidString, revizieDeBaza: 6,
                    date: .profil(ProfilSyncPayload(numeAfisat: "Alex"))
                ),
                ["display_name"]
            ),
            (
                OperatieSincronizare(
                    tip: "preferences", cheie: id.uuidString, revizieDeBaza: 7,
                    date: .preferinte(PreferinteSyncPatch(
                        tema: "forest", modAspect: "dark", accent: "verde", sunete: true,
                        haptice: true, animatii: false, mementoActiv: true, mementoMinute: 480
                    ))
                ),
                ["theme", "appearance_mode", "accent", "sounds_enabled", "haptics_enabled", "animations_enabled", "daily_reminder_enabled", "daily_reminder_minute"]
            ),
            (
                OperatieSincronizare(
                    tip: "character", cheie: id.uuidString, revizieDeBaza: 8,
                    date: .personaj(PatchPersonajSincronizare(personaj: personaj, campuri: [.nume]))
                ),
                ["display_name"]
            ),
            (
                OperatieSincronizare(
                    tip: "equipment", cheie: "armaPrincipala", revizieDeBaza: 9,
                    date: .echipament(PatchEchipamentSincronizare(identificatorObiect: "sabie_fier", esteEchipat: true))
                ),
                ["item_code", "equipped"]
            )
        ]

        for (operatie, cheiPayload) in operatii {
            let dateCodificate = try JSONEncoder().encode(operatie)
            let obiect = try XCTUnwrap(JSONSerialization.jsonObject(with: dateCodificate) as? [String: Any])
            let payload = try XCTUnwrap(obiect["data"] as? [String: Any])

            XCTAssertEqual(obiect["type"] as? String, operatie.tip)
            XCTAssertEqual(obiect["key"] as? String, operatie.cheie)
            XCTAssertEqual((obiect["base_revision"] as? NSNumber)?.int64Value, operatie.revizieDeBaza)
            XCTAssertEqual(Set(payload.keys), cheiPayload)
            XCTAssertNoThrow(try JSONDecoder().decode(OperatieSincronizare.self, from: dateCodificate))
        }
    }

    func testRandurileCloudDecodeazaNumeleCampurilorSupabase() throws {
        func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
            try JSONDecoder().decode(type, from: Data(json.utf8))
        }

        let id = "A9000000-0000-4000-8000-000000000009"
        let habit = try decode(
            RandObiceiRemote.self,
            #"{"id":"\#(id)","name":"Citit","habit_type":"pozitiv","difficulty":"mediu","category":"invatare","goal_value":15,"goal_unit":"minute","frequency_type":"zilnica","weekly_target":5,"created_at":"2026-12-01T10:00:00Z","revision":4}"#
        )
        XCTAssertEqual(habit.nume, "Citit")
        XCTAssertEqual(habit.tintaSaptamanala, 5)
        XCTAssertEqual(habit.revizie, 4)

        let completion = try decode(
            RandCompletareRemote.self,
            #"{"habit_id":"\#(id)","completed_on":"2026-12-12","outcome":"completed","revision":5}"#
        )
        XCTAssertEqual(completion.obiceiID.uuidString, id)
        XCTAssertEqual(completion.rezultat, "completed")

        let snapshot = try decode(
            RandInstantaneuRemote.self,
            #"{"id":"B9000000-0000-4000-8000-000000000009","snapshot_date":"2026-12-12","is_finalized":true,"revision":6}"#
        )
        XCTAssertTrue(snapshot.esteFinalizat)
        XCTAssertEqual(snapshot.revizie, 6)

        let entry = try decode(
            RandIntrareInstantaneuRemote.self,
            #"{"snapshot_id":"B9000000-0000-4000-8000-000000000009","habit_id":"\#(id)","habit_name":"Citit","daily_result":"completat","weekly_result":"completat"}"#
        )
        XCTAssertEqual(entry.idInstantaneu.uuidString, "B9000000-0000-4000-8000-000000000009")
        XCTAssertEqual(entry.rezultat, "completat")

        let building = try decode(
            RandCladireRemote.self,
            #"{"habit_id":"\#(id)","building_type":"biblioteca","position_x":0.25,"position_y":0.75,"revision":7}"#
        )
        XCTAssertEqual(building.x, 0.25)
        XCTAssertEqual(building.tip, "biblioteca")

        let profile = try decode(RandProfilRemote.self, #"{"display_name":"Alex","revision":8}"#)
        XCTAssertEqual(profile.numeAfisat, "Alex")

        let preferences = try decode(
            RandPreferinteRemote.self,
            #"{"theme":"forest","appearance_mode":"dark","accent":"verde","sounds_enabled":true,"haptics_enabled":false,"animations_enabled":true,"daily_reminder_enabled":true,"daily_reminder_minute":480,"revision":9}"#
        )
        XCTAssertEqual(preferences.modAspect, "dark")
        XCTAssertEqual(preferences.mementoMinute, 480)

        let character = try decode(
            RandPersonajRemote.self,
            #"{"display_name":"Erou","character_class":"mag","gender":"feminin","appearance":{"id":"\#(id)"},"revision":10}"#
        )
        XCTAssertEqual(character.nume, "Erou")
        XCTAssertEqual(character.appearance?.identificator, id)

        let equipment = try decode(RandEchipamentRemote.self, #"{"slot":"armaPrincipala","item_code":"sabie_fier","revision":11}"#)
        XCTAssertEqual(equipment.identificatorObiect, "sabie_fier")
        XCTAssertEqual(equipment.revizie, 11)

        let inventory = try decode(RandInventarCosmeticRemote.self, #"{"item_code":"sabie_fier"}"#)
        XCTAssertEqual(inventory.identificatorObiect, "sabie_fier")

        let catalog = try decode(RandCatalogCosmeticRemote.self, #"{"item_code":"sabie_fier","slot":"armaPrincipala"}"#)
        XCTAssertEqual(catalog.slot, "armaPrincipala")
    }

    func testDateleCloudSuntConvertiteInModeleleHabitEngineSiRevizii() throws {
        let utilizatorID = try XCTUnwrap(UUID(uuidString: "B9000000-0000-4000-8000-000000000009"))
        let obiceiID = try XCTUnwrap(UUID(uuidString: "A9000000-0000-4000-8000-000000000009"))
        let instantaneuID = try XCTUnwrap(UUID(uuidString: "C9000000-0000-4000-8000-000000000009"))
        let obicei = RandObiceiRemote(
            id: obiceiID, nume: "Citit", tip: "pozitiv", dificultate: "mediu", categorie: "invatare",
            obiectiv: 15, unitate: "minute", frecventa: "zilnica", tintaSaptamanala: nil,
            dataCrearii: "2026-12-01T10:00:00Z", arhivatLa: nil, stersLa: nil, revizie: 4
        )
        let completare = RandCompletareRemote(
            obiceiID: obiceiID, zi: "2026-12-12", rezultat: "completed", stearsaLa: nil, revizie: 5
        )
        let instantaneu = RandInstantaneuRemote(
            id: instantaneuID, zi: "2026-12-12", esteFinalizat: true, stersLa: nil, revizie: 6
        )
        let intrare = RandIntrareInstantaneuRemote(
            idInstantaneu: instantaneuID, obiceiID: obiceiID, nume: "Citit", tip: "pozitiv",
            obiectiv: 15, unitate: "minute", frecventa: "zilnica", tintaSaptamanala: nil,
            rezultat: "completat", rezultatSaptamanal: "completat"
        )
        let cladire = RandCladireRemote(
            obiceiID: obiceiID, tip: "biblioteca", x: 0.25, y: 0.75, revizie: 7
        )
        let profil = RandProfilRemote(numeAfisat: "Alex", revizie: 8)
        let preferinte = RandPreferinteRemote(
            tema: "forest", modAspect: "dark", accent: "petrol", sunete: true,
            haptice: false, animatii: true, mementoActiv: true, mementoMinute: 480, revizie: 9
        )
        let inventar = RandInventarCosmeticRemote(identificatorObiect: "sabie_fier")
        let catalog = RandCatalogCosmeticRemote(identificatorObiect: "sabie_fier", slot: "armaPrincipala")

        let cloud = try DateCloud(
            obiceiuri: [obicei], completari: [completare], instantanee: [instantaneu], intrari: [intrare],
            cladiri: [cladire], profiluri: [profil], preferinte: [preferinte], personaje: [],
            echipamente: [], inventar: [inventar], catalog: [catalog], utilizatorID: utilizatorID
        )

        XCTAssertEqual(cloud.stare.obiceiuri.first?.id, obiceiID)
        XCTAssertEqual(cloud.stare.obiceiuri.first?.frecventa, .zilnica)
        XCTAssertEqual(cloud.stare.completari.first?.zi.id, "1-2026-12-12")
        XCTAssertEqual(cloud.stare.instantaneeZilnice.first?.intrari.first?.rezultat, .completat)
        XCTAssertEqual(cloud.stare.pozitiiCladiri.first?.tipCladire, .biblioteca)
        XCTAssertEqual(cloud.preferinte.numeProfil, "Alex")
        XCTAssertEqual(cloud.preferinte.tema, .forest)
        XCTAssertEqual(cloud.preferinte.modAspect, .dark)
        XCTAssertEqual(cloud.reviziile["habit:\(obiceiID.uuidString)"], 4)
        XCTAssertEqual(cloud.reviziile["completion:\(obiceiID.uuidString):2026-12-12"], 5)
        XCTAssertEqual(cloud.reviziile["profile:\(utilizatorID.uuidString.lowercased())"], 8)
        XCTAssertEqual(cloud.coduriDetinute, ["sabie_fier"])
        XCTAssertEqual(cloud.sloturiCatalog["sabie_fier"], "armaPrincipala")
        XCTAssertTrue(cloud.areDateAplicatie)
    }

    func testMapareaDateCloudRespingeTipuriNecunoscute() throws {
        let obicei = RandObiceiRemote(
            id: UUID(), nume: "Citit", tip: "positive", dificultate: nil, categorie: nil,
            obiectiv: 15, unitate: "minute", frecventa: "zilnica", tintaSaptamanala: nil,
            dataCrearii: "2026-12-01T10:00:00Z", arhivatLa: nil, stersLa: nil, revizie: 1
        )

        XCTAssertThrowsError(try DateCloud(
            obiceiuri: [obicei], completari: [], instantanee: [], intrari: [], cladiri: [],
            profiluri: [], preferinte: [], personaje: [], echipamente: [], inventar: [], catalog: [],
            utilizatorID: UUID()
        ))
    }
}

final class RegresiiInterfataTests: XCTestCase {
    func testSkipOnboardingEsteValabilDoarInSesiuneFaraAutentificare() {
        XCTAssertTrue(PoliticaOnboarding.afiseazaIntroducerea(sesiuneValida: false, omisaInSesiune: false))
        XCTAssertFalse(PoliticaOnboarding.afiseazaIntroducerea(sesiuneValida: false, omisaInSesiune: true))
        XCTAssertFalse(PoliticaOnboarding.afiseazaIntroducerea(sesiuneValida: true, omisaInSesiune: false))
        XCTAssertTrue(
            PoliticaOnboarding.reseteazaSkipLaDelogare(
                sesiuneVeche: UUID(),
                sesiuneNoua: nil
            )
        )
        XCTAssertFalse(
            PoliticaOnboarding.reseteazaSkipLaDelogare(
                sesiuneVeche: nil,
                sesiuneNoua: nil
            )
        )
    }

    func testChecklistJourneyContineExclusivObiceiuriNegative() {
        let astazi = Date()
        let pozitive = Obicei(
            nume: "Citit", tip: .pozitiv, obiectiv: 20, unitate: .minute,
            frecventa: .zilnica, dataCrearii: astazi
        )
        let negative = Obicei(
            nume: "Reducerea timpului pe telefon", tip: .negativ, obiectiv: 1,
            unitate: .sesiuni, frecventa: .zilnica, dataCrearii: astazi
        )

        XCTAssertEqual(
            PoliticaChecklistJourney.obiceiuriNegative(din: [pozitive, negative]),
            [negative]
        )
        XCTAssertTrue(PoliticaChecklistJourney.obiceiuriNegative(din: [pozitive]).isEmpty)
    }

    func testPlanificatorJourneyPastreazaZiuaCurentaInteractivFaraEsuareAnticipata() throws {
        let calendar = calendarJourney()
        let azi = dataJourney(2026, 12, 14, calendar: calendar)
        let obicei = Obicei(
            nume: "Reducerea timpului pe telefon", tip: .negativ, obiectiv: 1,
            unitate: .sesiuni, frecventa: .zilnica,
            dataCrearii: calendar.date(byAdding: .day, value: -1, to: azi)!
        )
        let instantaneu = InstantaneuZi(
            zi: ZiCalendaristica(data: azi, calendar: calendar),
            intrari: [IntrareInstantaneuZi(obiceiID: obicei.id, nume: obicei.nume, tip: .negativ, frecventa: .zilnica, rezultat: .inAsteptare)]
        )

        let zi = try XCTUnwrap(PlanificatorJourney.construieste(
            din: StareObiceiuri(obiceiuri: [obicei], instantaneeZilnice: [instantaneu]),
            azi: azi,
            zileViitoare: 0,
            calendar: calendar
        ).first(where: { calendar.isDate($0.data, inSameDayAs: azi) }))

        XCTAssertEqual(zi.stare, .prezent)
        XCTAssertEqual(zi.ratate, 0)
    }

    func testPlanificatorJourneyNuInterpreteazaTargetulSaptamanalCaEsuareZilnica() throws {
        let calendar = calendarJourney()
        let azi = dataJourney(2026, 12, 14, calendar: calendar)
        let ieri = calendar.date(byAdding: .day, value: -1, to: azi)!
        let obicei = Obicei(
            nume: "Citit", obiectiv: 20, unitate: .minute,
            frecventa: .saptamanala(sesiuniTinta: 3), dataCrearii: ieri
        )
        let instantaneu = InstantaneuZi(
            zi: ZiCalendaristica(data: ieri, calendar: calendar),
            intrari: [IntrareInstantaneuZi(
                obiceiID: obicei.id,
                tip: .pozitiv,
                frecventa: .saptamanala(sesiuniTinta: 3),
                rezultat: .ratat,
                rezultatSaptamanal: .ratat
            )],
            esteFinalizat: true
        )

        let zi = try XCTUnwrap(PlanificatorJourney.construieste(
            din: StareObiceiuri(obiceiuri: [obicei], instantaneeZilnice: [instantaneu]),
            azi: azi,
            zileViitoare: 0,
            calendar: calendar
        ).first(where: { calendar.isDate($0.data, inSameDayAs: ieri) }))

        XCTAssertEqual(zi.stare, .necunoscuta)
        XCTAssertEqual(zi.ratate, 0)
    }

    func testPlanificatorJourneyPastreazaAbatereaObiceiuluiNegativCuFrecventaSaptamanala() throws {
        let calendar = calendarJourney()
        let azi = dataJourney(2026, 12, 14, calendar: calendar)
        let ieri = calendar.date(byAdding: .day, value: -1, to: azi)!
        let obicei = Obicei(
            nume: "Telefon", tip: .negativ, obiectiv: 3,
            unitate: .sesiuni, frecventa: .saptamanala(sesiuniTinta: 3), dataCrearii: ieri
        )
        let instantaneu = InstantaneuZi(
            zi: ZiCalendaristica(data: ieri, calendar: calendar),
            intrari: [IntrareInstantaneuZi(
                obiceiID: obicei.id,
                tip: .negativ,
                frecventa: obicei.frecventa,
                rezultat: .abatere
            )],
            esteFinalizat: true
        )

        let zi = try XCTUnwrap(PlanificatorJourney.construieste(
            din: StareObiceiuri(obiceiuri: [obicei], instantaneeZilnice: [instantaneu]),
            azi: azi,
            zileViitoare: 0,
            calendar: calendar
        ).first(where: { calendar.isDate($0.data, inSameDayAs: ieri) }))

        XCTAssertEqual(zi.stare, .abatere)
        XCTAssertEqual(zi.ratate, 1)
    }

    func testPlanificatorJourneyClasificaRezultatePastratePozitiveSiNegative() throws {
        let calendar = calendarJourney()
        let azi = dataJourney(2026, 12, 14, calendar: calendar)
        let ieri = calendar.date(byAdding: .day, value: -1, to: azi)!
        let pozitiv = Obicei(
            nume: "Citit", obiectiv: 20, unitate: .minute,
            frecventa: .zilnica, dataCrearii: ieri
        )
        let negativ = Obicei(
            nume: "Telefon", tip: .negativ, obiectiv: 1,
            unitate: .sesiuni, frecventa: .zilnica, dataCrearii: ieri
        )
        let snapshotSucces = InstantaneuZi(
            zi: ZiCalendaristica(data: ieri, calendar: calendar),
            intrari: [IntrareInstantaneuZi(obiceiID: pozitiv.id, tip: .pozitiv, frecventa: .zilnica, rezultat: .completat)],
            esteFinalizat: true
        )
        let snapshotAbatere = InstantaneuZi(
            zi: ZiCalendaristica(data: azi, calendar: calendar),
            intrari: [IntrareInstantaneuZi(obiceiID: negativ.id, tip: .negativ, frecventa: .zilnica, rezultat: .abatere)],
            esteFinalizat: true
        )
        let zile = PlanificatorJourney.construieste(
            din: StareObiceiuri(obiceiuri: [pozitiv, negativ], instantaneeZilnice: [snapshotSucces, snapshotAbatere]),
            azi: dataJourney(2026, 12, 15, calendar: calendar),
            zileViitoare: 0,
            calendar: calendar
        )

        XCTAssertEqual(zile.first(where: { calendar.isDate($0.data, inSameDayAs: ieri) })?.stare, .succes)
        XCTAssertEqual(zile.first(where: { calendar.isDate($0.data, inSameDayAs: azi) })?.stare, .abatere)
    }

    func testPlanificatorJourneyNuDeducEsuareaDinIstoricFaraSnapshot() throws {
        let calendar = calendarJourney()
        let azi = dataJourney(2026, 12, 14, calendar: calendar)
        let inceput = calendar.date(byAdding: .day, value: -2, to: azi)!
        let obicei = Obicei(
            nume: "Mișcare", obiectiv: 20, unitate: .minute,
            frecventa: .zilnica, dataCrearii: inceput
        )
        let zi = try XCTUnwrap(PlanificatorJourney.construieste(
            din: StareObiceiuri(obiceiuri: [obicei]),
            azi: azi,
            zileViitoare: 0,
            calendar: calendar
        ).first(where: { calendar.isDate($0.data, inSameDayAs: inceput) }))

        XCTAssertEqual(zi.stare, .necunoscuta)
        XCTAssertEqual(zi.ratate, 0)
    }

    func testPlanificatorJourneyPastreazaIstoricDePesteCinciSuteDeZile() throws {
        let calendar = calendarJourney()
        let azi = dataJourney(2026, 12, 14, calendar: calendar)
        let inceput = calendar.date(byAdding: .day, value: -500, to: azi)!
        let instantaneu = InstantaneuZi(zi: ZiCalendaristica(data: inceput, calendar: calendar))

        let zile = PlanificatorJourney.construieste(
            din: StareObiceiuri(instantaneeZilnice: [instantaneu]),
            azi: azi,
            zileViitoare: 0,
            calendar: calendar
        )

        XCTAssertEqual(zile.count, 501)
        XCTAssertEqual(zile.first?.stare, .faraObiective)
    }

    func testRamificariViitoareSuntPrevizualizariDerivateDinObiceiuriNegative() throws {
        let calendar = calendarJourney()
        let azi = dataJourney(2026, 12, 14, calendar: calendar)
        let ieri = calendar.date(byAdding: .day, value: -1, to: azi)!
        let obicei = Obicei(
            nume: "Telefon", tip: .negativ, obiectiv: 1,
            unitate: .sesiuni, frecventa: .zilnica, dataCrearii: ieri
        )
        let abatere = InstantaneuZi(
            zi: ZiCalendaristica(data: ieri, calendar: calendar),
            intrari: [IntrareInstantaneuZi(obiceiID: obicei.id, tip: .negativ, frecventa: .zilnica, rezultat: .abatere)]
        )
        let stare = StareObiceiuri(obiceiuri: [obicei], instantaneeZilnice: [abatere])
        let zile = PlanificatorJourney.construieste(
            din: stare,
            azi: azi,
            zileViitoare: 2,
            calendar: calendar
        )
        let primaRamificare = try XCTUnwrap(zile.first { calendar.isDate($0.data, inSameDayAs: calendar.date(byAdding: .day, value: 1, to: azi)!) })

        XCTAssertEqual(primaRamificare.ramificariPrevizualizare, 3)
        XCTAssertEqual(stare.instantaneeZilnice, [abatere])
    }

    func testSatConstruiesteCladiriDinProgresulSiPozitiileHabitEngine() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let azi = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14))!
        let obiceiID = UUID()
        let obicei = Obicei(
            id: obiceiID,
            nume: "Mișcare",
            tip: .pozitiv,
            categorie: .activitateFizica,
            obiectiv: 20,
            unitate: .minute,
            frecventa: .zilnica,
            dataCrearii: calendar.date(byAdding: .day, value: -10, to: azi)!
        )
        let zileCompletate = [-3, -2, -1].map { decalaj in
            CompletareObicei(
                obiceiID: obiceiID,
                zi: ZiCalendaristica(
                    data: calendar.date(byAdding: .day, value: decalaj, to: azi)!,
                    calendar: calendar
                )
            )
        }
        let pozitie = PozitieCladireObicei(
            obiceiID: obiceiID,
            x: 0.25,
            y: 0.75,
            tipCladire: .arena
        )
        let stare = StareObiceiuri(
            obiceiuri: [
                obicei,
                Obicei(
                    nume: "Arhivat",
                    tip: .pozitiv,
                    obiectiv: 10,
                    unitate: .minute,
                    frecventa: .zilnica,
                    dataCrearii: azi,
                    esteActiv: false
                ),
                Obicei(
                    nume: "Obicei negativ",
                    tip: .negativ,
                    obiectiv: 1,
                    unitate: .sesiuni,
                    frecventa: .zilnica,
                    dataCrearii: azi
                )
            ],
            completari: zileCompletate,
            pozitiiCladiri: [pozitie]
        )

        let cladiri = ConstructorLume3D.cladiri(din: stare, la: azi, calendar: calendar)
        let cladire = try XCTUnwrap(cladiri.first)
        let progresReal = MotorProgresObicei.calculeaza(pentru: obicei, in: stare, la: azi, calendar: calendar)

        XCTAssertEqual(cladiri.count, 1)
        XCTAssertEqual(cladire.id, obiceiID)
        XCTAssertEqual(cladire.tip, .arena)
        XCTAssertEqual(cladire.nivel, progresReal.nivelCladire)
        XCTAssertEqual(cladire.nivel, 1)
        XCTAssertEqual(cladire.pozitie.x, -1.375, accuracy: 0.0001)
        XCTAssertEqual(cladire.pozitie.z, 1.1275, accuracy: 0.0001)
    }

    private func calendarJourney() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func dataJourney(_ an: Int, _ luna: Int, _ zi: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: an, month: luna, day: zi))!
    }
}

@MainActor
final class InitializareProfilDemoTests: XCTestCase {
    func testInitializareaRadaciniiDemoScrieDateleSiLePastreazaLaRelansare() throws {
        let profil = ProfilLocalHabitQuest.auditDemo(id: "sprint04-\(UUID().uuidString)")
        defer { curata(profil) }
        _ = EcranAcasa(esteDemo: true, profilLocal: profil)

        let dupaPornire = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: profil.fisierObiceiuri)
        )
        XCTAssertEqual(dupaPornire.stare.obiceiuri.count, 16)
        XCTAssertEqual(dupaPornire.stare.instantaneeZilnice.count, 180)
        XCTAssertTrue(profil.defaults.bool(forKey: InitializatorProfilDemo.cheiePreferinta))

        _ = EcranAcasa(esteDemo: true, profilLocal: profil)
        let dupaRelansare = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: profil.fisierObiceiuri)
        )
        XCTAssertEqual(dupaRelansare.stare.obiceiuri.count, 16)
        XCTAssertEqual(dupaRelansare.stare.instantaneeZilnice.count, 180)
    }

    func testDateleExistenteNuSuntSuprascriseLaPrimaInitializare() throws {
        let profil = ProfilLocalHabitQuest.auditDemo(id: "sprint04-existing-\(UUID().uuidString)")
        defer { curata(profil) }
        let gestionar = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: profil.fisierObiceiuri)
        )
        let rezultat = gestionar.creeazaObicei(
            nume: "Obiceiul meu",
            obiectiv: 1,
            unitate: .sesiuni,
            frecventa: .zilnica
        )
        guard case .success = rezultat else { return XCTFail("Nu s-a putut pregăti fixture-ul local.") }

        _ = EcranAcasa(esteDemo: true, profilLocal: profil)
        let reloaded = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: profil.fisierObiceiuri)
        )
        XCTAssertEqual(reloaded.stare.obiceiuri.map(\.nume), ["Obiceiul meu"])
        XCTAssertTrue(profil.defaults.bool(forKey: InitializatorProfilDemo.cheiePreferinta))
    }

    func testProfilDemoGolitIntentionalNuEsteReumplut() throws {
        let profil = ProfilLocalHabitQuest.auditDemo(id: "sprint04-empty-\(UUID().uuidString)")
        defer { curata(profil) }
        _ = EcranAcasa(esteDemo: true, profilLocal: profil)
        let gestionar = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: profil.fisierObiceiuri)
        )
        try gestionar.importaCopia(StareObiceiuri())

        _ = EcranAcasa(esteDemo: true, profilLocal: profil)
        let reloaded = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: profil.fisierObiceiuri)
        )
        XCTAssertTrue(reloaded.stare.obiceiuri.isEmpty)
        XCTAssertTrue(reloaded.stare.completari.isEmpty)
        XCTAssertTrue(profil.defaults.bool(forKey: InitializatorProfilDemo.cheiePreferinta))
    }

    private func curata(_ profil: ProfilLocalHabitQuest) {
        try? FileManager.default.removeItem(at: profil.fisierObiceiuri.deletingLastPathComponent())
        let idAudit = String(profil.id.dropFirst("audit-".count))
        UserDefaults.standard.removePersistentDomain(
            forName: "com.alexpintilie.habitquest.visual-audit.\(idAudit)"
        )
    }

}
