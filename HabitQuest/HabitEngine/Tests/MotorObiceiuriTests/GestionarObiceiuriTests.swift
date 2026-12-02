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

    func testEditeazaObiceiPastreazaIDulIstoriculSiPersistenta() throws {
        var acum = data("2026-11-16T12:00:00Z")
        let (gestionar, fisier) = try creeazaGestionar(data: { acum })
        let id = try creeazaHabit(in: gestionar)
        let altID = try creeazaHabit(in: gestionar)

        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        acum = data("2026-11-17T12:00:00Z")
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: altID, esteCompletat: true))

        let obiceiInitial = try XCTUnwrap(gestionar.stare.obiceiuri.first { $0.id == id })
        let completariInitiale = gestionar.stare.completari

        XCTAssertNil(eroare(gestionar.editeazaObicei(
            id,
            nume: "  Citit   dimineața ",
            obiectiv: 45,
            unitate: .sesiuni,
            frecventa: .saptamanala(sesiuniTinta: 4)
        )))

        let obiceiEditat = try XCTUnwrap(gestionar.stare.obiceiuri.first { $0.id == id })
        XCTAssertEqual(obiceiEditat.id, obiceiInitial.id)
        XCTAssertEqual(obiceiEditat.dataCrearii, obiceiInitial.dataCrearii)
        XCTAssertEqual(obiceiEditat.nume, "Citit dimineața")
        XCTAssertEqual(obiceiEditat.obiectiv, 45)
        XCTAssertEqual(obiceiEditat.unitate, .sesiuni)
        XCTAssertEqual(obiceiEditat.frecventa, .saptamanala(sesiuniTinta: 4))
        XCTAssertEqual(gestionar.stare.completari, completariInitiale)

        let reincarcat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { acum }
        )
        XCTAssertEqual(reincarcat.stare.obiceiuri.first { $0.id == id }, obiceiEditat)
        XCTAssertEqual(reincarcat.stare.completari, completariInitiale)
    }

    func testEditareaRespingeDateInvalideFaraModificari() throws {
        let (gestionar, _) = try creeazaGestionar()
        let id = try creeazaHabit(in: gestionar)
        let stareInitiala = gestionar.stare

        XCTAssertEqual(
            eroare(gestionar.editeazaObicei(
                id,
                nume: "Citit",
                obiectiv: 0,
                unitate: .minute,
                frecventa: .zilnica
            )),
            .obiectivInvalid
        )
        XCTAssertEqual(gestionar.stare, stareInitiala)
    }

    func testArhivareaAscundeObiceiulSiPastreazaIstoriculDupaReincarcare() throws {
        let (gestionar, fisier) = try creeazaGestionar()
        let id = try creeazaHabit(in: gestionar)
        let altID = try creeazaHabit(in: gestionar)
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        let completariInitiale = gestionar.completari(pentru: id)

        XCTAssertNil(eroare(gestionar.seteazaActivitatea(false, pentru: id)))
        XCTAssertFalse(gestionar.obiceiuriActive.contains { $0.id == id })
        XCTAssertTrue(gestionar.obiceiuriActive.contains { $0.id == altID })
        XCTAssertTrue(gestionar.obiceiuriArhivate.contains { $0.id == id })
        XCTAssertEqual(gestionar.completari(pentru: id), completariInitiale)
        XCTAssertFalse(gestionar.seteazaCompletarea(pentru: id, esteCompletat: false))

        let reincarcat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar
        )
        XCTAssertFalse(reincarcat.stare.obiceiuri.first?.esteActiv ?? true)
        XCTAssertTrue(reincarcat.obiceiuriActive.contains { $0.id == altID })
        XCTAssertEqual(reincarcat.completari(pentru: id), completariInitiale)
    }

    func testReactivareaRestaureazaObiceiulFaraPierdereaProgresului() throws {
        let (gestionar, fisier) = try creeazaGestionar()
        let id = try creeazaHabit(in: gestionar)
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        let completariInitiale = gestionar.completari(pentru: id)
        XCTAssertNil(eroare(gestionar.seteazaActivitatea(false, pentru: id)))

        XCTAssertNil(eroare(gestionar.seteazaActivitatea(true, pentru: id)))
        XCTAssertTrue(gestionar.obiceiuriActive.contains { $0.id == id })
        XCTAssertFalse(gestionar.obiceiuriArhivate.contains { $0.id == id })
        XCTAssertEqual(gestionar.completari(pentru: id), completariInitiale)

        let reincarcat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar
        )
        XCTAssertTrue(reincarcat.stare.obiceiuri.first?.esteActiv ?? false)
        XCTAssertEqual(reincarcat.completari(pentru: id), completariInitiale)
    }

    func testStergereaEliminaDoarObiceiulSelectatSiCompletareaSa() throws {
        var acum = data("2026-11-16T12:00:00Z")
        let (gestionar, fisier) = try creeazaGestionar(data: { acum })
        let idSters = try creeazaHabit(in: gestionar)
        let idPastrat = try creeazaHabit(in: gestionar)
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: idSters, esteCompletat: true))
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: idPastrat, esteCompletat: true))
        acum = data("2026-11-17T12:00:00Z")
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: idSters, esteCompletat: true))
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: idPastrat, esteCompletat: true))
        let completariPastrate = gestionar.completari(pentru: idPastrat)

        XCTAssertNil(eroare(gestionar.stergeObicei(idSters)))
        XCTAssertFalse(gestionar.stare.obiceiuri.contains { $0.id == idSters })
        XCTAssertEqual(gestionar.completari(pentru: idSters), [])
        XCTAssertEqual(gestionar.completari(pentru: idPastrat), completariPastrate)

        let reincarcat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { acum }
        )
        XCTAssertFalse(reincarcat.stare.obiceiuri.contains { $0.id == idSters })
        XCTAssertTrue(reincarcat.stare.obiceiuri.contains { $0.id == idPastrat })
        XCTAssertEqual(reincarcat.completari(pentru: idPastrat), completariPastrate)
    }

    func testEsuareaPersistenteiPastreazaStareaDinMemorie() throws {
        let obicei = Obicei(
            nume: "Citit",
            obiectiv: 30,
            unitate: .minute,
            frecventa: .zilnica,
            dataCrearii: data("2026-11-16T12:00:00Z")
        )
        let completare = CompletareObicei(
            obiceiID: obicei.id,
            zi: ZiCalendaristica(data: data("2026-11-16T12:00:00Z"), calendar: calendar)
        )
        let stareInitiala = StareObiceiuri(obiceiuri: [obicei], completari: [completare])
        let gestionar = GestionarObiceiuri(
            depozit: DepozitCuSalvareEsuata(stare: stareInitiala),
            calendar: calendar
        )

        XCTAssertEqual(
            eroare(gestionar.editeazaObicei(
                obicei.id,
                nume: "Citit dimineața",
                obiectiv: 45,
                unitate: .minute,
                frecventa: .zilnica
            )),
            .salvareEsuata
        )
        XCTAssertEqual(eroare(gestionar.seteazaActivitatea(false, pentru: obicei.id)), .salvareEsuata)
        XCTAssertEqual(eroare(gestionar.stergeObicei(obicei.id)), .salvareEsuata)
        XCTAssertEqual(gestionar.stare, stareInitiala)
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

    private func eroare(_ rezultat: Result<Void, EroareOperatieObicei>) -> EroareOperatieObicei? {
        guard case let .failure(eroare) = rezultat else { return nil }
        return eroare
    }

    private func data(_ valoare: String) -> Date {
        ISO8601DateFormatter().date(from: valoare)!
    }
}

private struct DepozitCuSalvareEsuata: DepozitObiceiuri {
    let stare: StareObiceiuri

    func incarca() throws -> StareObiceiuri {
        stare
    }

    func salveaza(_ stare: StareObiceiuri) throws {
        throw EroareDepozit.test
    }
}

private enum EroareDepozit: Error {
    case test
}
