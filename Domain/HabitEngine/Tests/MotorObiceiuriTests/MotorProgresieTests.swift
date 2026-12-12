import Foundation
import XCTest
@testable import MotorObiceiuri

@MainActor
final class MotorProgresieTests: XCTestCase {
    func testPersistentaProgresieiEsteSeparataIntreDomenii() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let data = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11))!
        let numeSuiteDemo = "MotorProgresieTests-Demo-\(UUID().uuidString)"
        let numeSuiteCont = "MotorProgresieTests-Cont-\(UUID().uuidString)"
        let defaultsDemo = try XCTUnwrap(UserDefaults(suiteName: numeSuiteDemo))
        let defaultsCont = try XCTUnwrap(UserDefaults(suiteName: numeSuiteCont))
        defer {
            defaultsDemo.removePersistentDomain(forName: numeSuiteDemo)
            defaultsCont.removePersistentDomain(forName: numeSuiteCont)
        }

        let obicei = Obicei(
            nume: "Citit",
            obiectiv: 10,
            unitate: .minute,
            frecventa: .zilnica,
            dataCrearii: data
        )
        let completare = CompletareObicei(
            obiceiID: obicei.id,
            zi: ZiCalendaristica(data: data, calendar: calendar)
        )
        let progresieDemo = MotorProgresie(defaults: defaultsDemo, calendar: calendar, dataCurenta: { data })
        progresieDemo.reconciliaza(
            cu: StareObiceiuri(obiceiuri: [obicei], completari: [completare]),
            la: data
        )

        XCTAssertNotNil(defaultsDemo.data(forKey: MotorProgresie.cheiePersistenta))
        XCTAssertNil(defaultsCont.data(forKey: MotorProgresie.cheiePersistenta))

        let progresieCont = MotorProgresie(defaults: defaultsCont, calendar: calendar, dataCurenta: { data })
        XCTAssertEqual(progresieCont.raport.completariIstorice, 0)
    }

    func testResetareaProgresieiStergeDoarStareaProgresieiProfiluluiCurent() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let data = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11))!
        let numeSuite = "MotorProgresieTests-Reset-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: numeSuite))
        defer { defaults.removePersistentDomain(forName: numeSuite) }

        let obicei = Obicei(nume: "Citit", obiectiv: 10, unitate: .minute, frecventa: .zilnica, dataCrearii: data)
        let completare = CompletareObicei(obiceiID: obicei.id, zi: ZiCalendaristica(data: data, calendar: calendar))
        let progresie = MotorProgresie(defaults: defaults, calendar: calendar, dataCurenta: { data })
        progresie.reconciliaza(cu: StareObiceiuri(obiceiuri: [obicei], completari: [completare]), la: data)
        XCTAssertEqual(progresie.raport.completariIstorice, 1)

        XCTAssertTrue(progresie.reseteaza())
        XCTAssertEqual(progresie.raport.experientaTotala, 0)
        XCTAssertEqual(progresie.raport.completariIstorice, 0)

        let reincarcata = MotorProgresie(defaults: defaults, calendar: calendar, dataCurenta: { data })
        XCTAssertEqual(reincarcata.raport.experientaTotala, 0)
        XCTAssertEqual(reincarcata.raport.completariIstorice, 0)
    }

    func testRevendicareaMisiuniiNuAcordaCharacterXP() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4

        let data = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11))!
        let inceputObicei = calendar.date(byAdding: .day, value: -60, to: data)!
        let obicei = Obicei(
            nume: "Citit",
            dificultate: .mediu,
            obiectiv: 10,
            unitate: .minute,
            frecventa: .zilnica,
            dataCrearii: inceputObicei
        )

        let completari = stride(from: 1, through: 43, by: 2).compactMap { zileInUrma -> CompletareObicei? in
            guard let zi = calendar.date(byAdding: .day, value: -zileInUrma, to: data) else { return nil }
            return CompletareObicei(obiceiID: obicei.id, zi: ZiCalendaristica(data: zi, calendar: calendar))
        }

        var starePersistenta = StareProgresie()
        starePersistenta.evenimenteCompletare = completari.map {
            EvenimentCompletare(id: $0.id, zi: $0.zi, xp: 20, categorie: nil, esteActiv: true)
        }
        starePersistenta.completariIstoriceMaxime = 25
        starePersistenta.categoriiCompletariMigrata = true

        let numeSuite = "MotorProgresieTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: numeSuite))
        defer { defaults.removePersistentDomain(forName: numeSuite) }
        defaults.set(try JSONEncoder().encode(starePersistenta), forKey: MotorProgresie.cheiePersistenta)

        let progresie = MotorProgresie(defaults: defaults, calendar: calendar, dataCurenta: { data })
        progresie.reconciliaza(
            cu: StareObiceiuri(obiceiuri: [obicei], completari: completari),
            la: data
        )

        XCTAssertEqual(progresie.raport.nivel, 3)
        XCTAssertEqual(progresie.raport.experientaTotala, 350)
        XCTAssertTrue(progresie.revendicaMisiune("journey-25"))

        XCTAssertEqual(progresie.raport.nivel, 3)
        XCTAssertEqual(progresie.raport.experientaTotala, 350)
        XCTAssertTrue(progresie.tranzactii.contains { $0.id == "recompensa-journey-25" })
        XCTAssertFalse(progresie.revendicaMisiune("journey-25"))
    }

    func testRataCompletareIncludeObiceiurileSaptamanale() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4

        let data = calendar.date(from: DateComponents(year: 2026, month: 12, day: 13))!
        let inceputObicei = calendar.date(byAdding: .day, value: -14, to: data)!
        let obicei = Obicei(
            nume: "Alergare",
            obiectiv: 3,
            unitate: .sesiuni,
            frecventa: .saptamanala(sesiuniTinta: 3),
            dataCrearii: inceputObicei
        )
        let completari = [1, 3].compactMap { zileInUrma -> CompletareObicei? in
            guard let zi = calendar.date(byAdding: .day, value: -zileInUrma, to: data) else { return nil }
            return CompletareObicei(obiceiID: obicei.id, zi: ZiCalendaristica(data: zi, calendar: calendar))
        }

        let numeSuite = "MotorProgresieTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: numeSuite))
        defer { defaults.removePersistentDomain(forName: numeSuite) }

        let progresie = MotorProgresie(defaults: defaults, calendar: calendar, dataCurenta: { data })
        progresie.reconciliaza(
            cu: StareObiceiuri(obiceiuri: [obicei], completari: completari),
            la: data
        )

        XCTAssertEqual(progresie.raport.rataCompletare7Zile, 2.0 / 3.0, accuracy: 0.0001)
    }

    func testIstoriculZilnicPastreazaEtapaDupaStergereaObiceiului() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let data = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11))!
        let ziCompletare = calendar.date(byAdding: .day, value: -2, to: data)!
        let eveniment = EvenimentCompletare(
            id: "obicei-sters-2026-12-09",
            zi: ZiCalendaristica(data: ziCompletare, calendar: calendar),
            xp: 10,
            categorie: nil,
            esteActiv: true
        )

        var stare = StareProgresie()
        stare.evenimenteCompletare = [eveniment]
        stare.categoriiCompletariMigrata = true

        let numeSuite = "MotorProgresieTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: numeSuite))
        defer { defaults.removePersistentDomain(forName: numeSuite) }
        defaults.set(try JSONEncoder().encode(stare), forKey: MotorProgresie.cheiePersistenta)

        let progresie = MotorProgresie(defaults: defaults, calendar: calendar, dataCurenta: { data })
        progresie.reconciliaza(cu: StareObiceiuri(), la: data)

        let ziSalvata = try XCTUnwrap(progresie.raport.istoricZilnic.first)
        XCTAssertEqual(ziSalvata.zi, calendar.startOfDay(for: ziCompletare))
        XCTAssertEqual(ziSalvata.completariActive, 0)
        XCTAssertEqual(ziSalvata.evenimenteIstorice, 1)
    }
}
