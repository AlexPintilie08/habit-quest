import Foundation
import XCTest
@testable import MotorObiceiuri

@MainActor
final class GestionarObiceiuriTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_GB")
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    func testCreazaObiceiValidSiCurataSpatiile() throws {
        let (gestionar, _) = try creeazaGestionar()

        let rezultat = gestionar.creeazaObicei(
            nume: "  Citit   seara  ",
            obiectiv: 30,
            unitate: .minute,
            frecventa: .zilnica
        )

        guard case let .success(id) = rezultat else {
            return XCTFail("Obiceiul valid trebuia creat.")
        }

        XCTAssertEqual(gestionar.stare.obiceiuri.first?.id, id)
        XCTAssertEqual(gestionar.stare.obiceiuri.first?.nume, "Citit seara")
        XCTAssertEqual(gestionar.stare.obiceiuri.first?.tip, .pozitiv)
        XCTAssertTrue(gestionar.stare.obiceiuri.first?.esteActiv == true)
    }

    func testRespingeNumeleGolSiObiectiveleInvalide() throws {
        let (gestionar, _) = try creeazaGestionar()

        XCTAssertEqual(
            eroare(gestionar.creeazaObicei(
                nume: " \n ", obiectiv: 30, unitate: .minute, frecventa: .zilnica
            )),
            .numeGol
        )
        XCTAssertEqual(
            eroare(gestionar.creeazaObicei(
                nume: "Citit", obiectiv: 0, unitate: .minute, frecventa: .zilnica
            )),
            .obiectivInvalid
        )
        XCTAssertEqual(
            eroare(gestionar.creeazaObicei(
                nume: "Citit", obiectiv: 1441, unitate: .minute, frecventa: .zilnica
            )),
            .obiectivInvalid
        )
        XCTAssertEqual(
            eroare(gestionar.creeazaObicei(
                nume: "Sport", obiectiv: 1, unitate: .sesiuni,
                frecventa: .saptamanala(sesiuniTinta: 8)
            )),
            .frecventaInvalida
        )
    }

    func testSalveazaSiReincarcaObiceiulSiCompletarea() throws {
        let ziTest = data("2026-11-16T12:00:00Z")
        let (gestionar, fisier) = try creeazaGestionar(data: { ziTest })
        let rezultat = gestionar.creeazaObicei(
            nume: "Citit", obiectiv: 30, unitate: .minute, frecventa: .zilnica
        )
        guard case let .success(id) = rezultat else {
            return XCTFail("Obiceiul valid trebuia creat.")
        }
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))

        let reinitializat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { ziTest }
        )

        XCTAssertEqual(reinitializat.stare.obiceiuri.first?.nume, "Citit")
        XCTAssertTrue(reinitializat.esteCompletatAstazi(id))
    }

    func testBifeazaDebifeazaSiPrevineDuplicateleInAceeasiZi() throws {
        let (gestionar, _) = try creeazaGestionar()
        let id = try creeazaHabit(in: gestionar)

        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        XCTAssertEqual(gestionar.stare.completari.count, 1)

        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: false))
        XCTAssertFalse(gestionar.esteCompletatAstazi(id))
        XCTAssertTrue(gestionar.stare.completari.isEmpty)
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        XCTAssertEqual(gestionar.stare.completari.count, 1)
    }

    func testProgresulSaptamanalPermiteDepasireaTinteiFaraDuplicate() throws {
        var acum = data("2026-11-16T12:00:00Z")
        let (gestionar, _) = try creeazaGestionar(data: { acum })
        let id = try creeazaHabit(
            in: gestionar,
            frecventa: .saptamanala(sesiuniTinta: 3)
        )
        let obicei = try XCTUnwrap(gestionar.stare.obiceiuri.first)

        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        acum = data("2026-11-18T12:00:00Z")
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        acum = data("2026-11-20T12:00:00Z")
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        acum = data("2026-11-21T12:00:00Z")
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))

        XCTAssertEqual(gestionar.progresSaptamanal(pentru: obicei), 4)
        XCTAssertEqual(gestionar.stare.completari.count, 4)
    }

    func testSaptamanaNouaReseteazaProgresulPastreazaIstoricul() throws {
        var acum = data("2026-11-22T12:00:00Z")
        let (gestionar, _) = try creeazaGestionar(data: { acum })
        let id = try creeazaHabit(
            in: gestionar,
            frecventa: .saptamanala(sesiuniTinta: 3)
        )
        let obicei = try XCTUnwrap(gestionar.stare.obiceiuri.first)

        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        XCTAssertEqual(gestionar.progresSaptamanal(pentru: obicei), 1)

        acum = data("2026-11-23T00:01:00Z")
        XCTAssertEqual(gestionar.progresSaptamanal(pentru: obicei), 0)
        XCTAssertEqual(gestionar.stare.completari.count, 1)

        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        XCTAssertEqual(gestionar.progresSaptamanal(pentru: obicei), 1)
        XCTAssertEqual(gestionar.stare.completari.count, 2)
    }

    func testTrecereaPesteMiezulNoptiiFolosesteZileCalendaristiceLocale() throws {
        var calendarLocal = calendar
        calendarLocal.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Bucharest"))
        var acum = data("2026-11-16T21:59:00Z")
        let (gestionar, _) = try creeazaGestionar(data: { acum }, calendar: calendarLocal)
        let id = try creeazaHabit(in: gestionar)

        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        acum = data("2026-11-16T22:01:00Z")

        XCTAssertFalse(gestionar.esteCompletatAstazi(id))
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        XCTAssertTrue(gestionar.esteCompletatAstazi(id))
        XCTAssertEqual(gestionar.stare.completari.count, 2)
        XCTAssertNotEqual(gestionar.stare.completari[0].zi, gestionar.stare.completari[1].zi)
    }

    private func creeazaGestionar(
        data: @escaping () -> Date = { Date(timeIntervalSince1970: 0) },
        calendar: Calendar? = nil
    ) throws -> (GestionarObiceiuri, URL) {
        let director = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(
            at: director,
            withIntermediateDirectories: true
        )
        let fisier = director.appendingPathComponent("obiceiuri.json")
        let gestionar = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar ?? self.calendar,
            dataCurenta: data
        )
        return (gestionar, fisier)
    }

    private func creeazaHabit(
        in gestionar: GestionarObiceiuri,
        frecventa: FrecventaObicei = .zilnica
    ) throws -> UUID {
        let rezultat = gestionar.creeazaObicei(
            nume: "Citit",
            obiectiv: 30,
            unitate: .minute,
            frecventa: frecventa
        )
        guard case let .success(id) = rezultat else {
            throw NSError(domain: "TestObiceiuri", code: 1)
        }
        return id
    }

    private func eroare(_ rezultat: Result<UUID, EroareOperatieObicei>) -> EroareOperatieObicei? {
        guard case let .failure(eroare) = rezultat else { return nil }
        return eroare
    }

    private func data(_ valoare: String) -> Date {
        ISO8601DateFormatter().date(from: valoare)!
    }
}
