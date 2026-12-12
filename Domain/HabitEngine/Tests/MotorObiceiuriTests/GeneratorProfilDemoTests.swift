import Foundation
import XCTest
@testable import MotorObiceiuri

final class GeneratorProfilDemoTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ro_RO")
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    private var dataCurenta: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 12))!
    }

    func testGenereazaProfilDeterministCuSaisprezeceObiceiuriSi180DeZile() throws {
        let stare = GeneratorProfilDemo.genereaza(dataCurenta: dataCurenta, calendar: calendar)
        let repetata = GeneratorProfilDemo.genereaza(dataCurenta: dataCurenta, calendar: calendar)

        XCTAssertEqual(stare, repetata)
        XCTAssertEqual(stare.obiceiuri.count, 16)
        XCTAssertEqual(stare.obiceiuri.filter { $0.tip == .pozitiv }.count, 11)
        XCTAssertEqual(stare.obiceiuri.filter { $0.tip == .negativ }.count, 5)
        XCTAssertEqual(Set(stare.obiceiuri.map(\.dataCrearii)).count, 16)
        XCTAssertEqual(stare.instantaneeZilnice.count, GeneratorProfilDemo.numarZileIstoric)
        XCTAssertEqual(Set(stare.instantaneeZilnice.map(\.id)).count, 180)
        XCTAssertFalse(stare.instantaneeZilnice.first(where: { $0.zi == ZiCalendaristica(data: dataCurenta, calendar: calendar) })?.esteFinalizat ?? true)
        XCTAssertTrue(stare.instantaneeZilnice.filter { $0.zi != ZiCalendaristica(data: dataCurenta, calendar: calendar) }.allSatisfy(\.esteFinalizat))
        XCTAssertNoThrow(try StocareObiceiuriJSON.valideazaCopia(stare))
    }

    func testPastreazaLimiteleCalendaristiceSiAliniereaRezultatelor() throws {
        let stare = GeneratorProfilDemo.genereaza(dataCurenta: dataCurenta, calendar: calendar)
        let iduri = Set(stare.obiceiuri.map(\.id))
        let azi = calendar.startOfDay(for: dataCurenta)
        let inceputIstoric = calendar.date(byAdding: .day, value: -179, to: azi)!
        let zileInstantanee = Set(stare.instantaneeZilnice.compactMap { instantaneu in
            instantaneu.zi.data(in: calendar).map { calendar.startOfDay(for: $0) }
        })

        XCTAssertEqual(zileInstantanee.count, 180)
        XCTAssertTrue(zileInstantanee.contains(azi))
        XCTAssertTrue(zileInstantanee.contains(inceputIstoric))

        for completare in stare.completari {
            let obicei = try XCTUnwrap(stare.obiceiuri.first { $0.id == completare.obiceiID })
            let zi = calendar.startOfDay(for: try XCTUnwrap(completare.zi.data(in: calendar)))
            XCTAssertEqual(obicei.tip, .pozitiv)
            XCTAssertGreaterThanOrEqual(zi, calendar.startOfDay(for: obicei.dataCrearii))
            XCTAssertLessThan(zi, azi)
            XCTAssertTrue(iduri.contains(completare.obiceiID))
            XCTAssertEqual(stare.instantaneeZilnice.first { $0.zi == completare.zi }?.intrari.first { $0.obiceiID == completare.obiceiID }?.rezultat, .completat)
        }

        XCTAssertTrue(stare.instantaneeZilnice.allSatisfy { instantaneu in
            instantaneu.intrari.allSatisfy { iduri.contains($0.obiceiID) }
        })
        XCTAssertTrue(stare.instantaneeZilnice.flatMap(\.intrari).contains { $0.rezultat == .necunoscut })
        XCTAssertTrue(stare.instantaneeZilnice.flatMap(\.intrari).contains { $0.rezultat == .ratat })

        let rezultatAzi = try XCTUnwrap(stare.instantaneeZilnice.first { $0.zi == ZiCalendaristica(data: azi, calendar: calendar) })
        XCTAssertTrue(rezultatAzi.intrari.allSatisfy { $0.rezultat == .inAsteptare })
        XCTAssertTrue(rezultatAzi.evenimenteRPG.isEmpty)
    }

    func testIstoriculPregatesteMilestoneRestaurareSiBossFaraSetareaDirectaAProgresului() throws {
        let stare = GeneratorProfilDemo.genereaza(dataCurenta: dataCurenta, calendar: calendar)
        let lectura = try XCTUnwrap(stare.obiceiuri.first { $0.nume == "Citește" })
        let miscare = try XCTUnwrap(stare.obiceiuri.first { $0.nume == "Fă mișcare" })
        let fumat = try XCTUnwrap(stare.obiceiuri.first { $0.nume == "Evită fumatul" })

        let progresLectura = MotorProgresObicei.calculeaza(pentru: lectura, in: stare, la: dataCurenta, calendar: calendar)
        XCTAssertEqual(progresLectura.progresCurent, 149)
        XCTAssertEqual(progresLectura.pragUrmator, 150)

        let progresMiscare = MotorProgresObicei.calculeaza(pentru: miscare, in: stare, la: dataCurenta, calendar: calendar)
        XCTAssertEqual(progresMiscare.progresCurent, 35)
        XCTAssertEqual(progresMiscare.abateriConsecutive, 4)
        XCTAssertEqual(progresMiscare.nivelCladire, 2)

        let stareBoss = MotorProgresObicei.boss(pentru: fumat, in: stare, la: dataCurenta, calendar: calendar)
        XCTAssertEqual(stareBoss.puncteViata, 1)
        XCTAssertEqual(stareBoss.pragAtins, 66)
        XCTAssertEqual(stare.instantaneeZilnice.flatMap(\.evenimenteRPG).filter { $0.obiceiID == fumat.id && $0.tip == .lovituraBoss }.count, 147)
    }

    func testRezultateleSaptamanaleSuntDerivateDinSesiuni() throws {
        let stare = GeneratorProfilDemo.genereaza(dataCurenta: dataCurenta, calendar: calendar)
        let obicei = try XCTUnwrap(stare.obiceiuri.first { $0.nume == "Învață programare" })
        guard case let .saptamanala(tinta) = obicei.frecventa else { return XCTFail("Obiceiul trebuie să aibă frecvență săptămânală.") }

        let intrari = stare.instantaneeZilnice.compactMap { instantaneu -> (Date, IntrareInstantaneuZi)? in
            guard let data = instantaneu.zi.data(in: calendar),
                  let intrare = instantaneu.intrari.first(where: { $0.obiceiID == obicei.id }),
                  intrare.rezultatSaptamanal != nil else { return nil }
            return (data, intrare)
        }
        XCTAssertFalse(intrari.isEmpty)

        for (data, intrare) in intrari {
            let inceput = try XCTUnwrap(calendar.dateInterval(of: .weekOfYear, for: data)?.start)
            let sesiuni = stare.completari.filter { completare in
                guard completare.obiceiID == obicei.id,
                      let dataCompletarii = completare.zi.data(in: calendar) else { return false }
                return calendar.dateInterval(of: .weekOfYear, for: dataCompletarii)?.start == inceput
            }.count
            XCTAssertEqual(intrare.rezultatSaptamanal, sesiuni >= tinta ? .completat : .ratat)
        }

        let azi = ZiCalendaristica(data: dataCurenta, calendar: calendar)
        XCTAssertTrue(stare.instantaneeZilnice.first { $0.zi == azi }?.intrari.first { $0.obiceiID == obicei.id }?.rezultatSaptamanal == nil)
    }
}
