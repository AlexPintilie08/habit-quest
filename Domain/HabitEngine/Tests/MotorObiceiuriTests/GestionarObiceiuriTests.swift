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

    func testDepoziteLocaleDiferiteIsiPastreazaDateleSeparate() throws {
        let director = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: director) }

        let fisierDemo = director.appendingPathComponent("demo/obiceiuri.json")
        let fisierCont = director.appendingPathComponent("cont/obiceiuri.json")
        let gestionarDemo = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisierDemo),
            calendar: calendar
        )
        let gestionarCont = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisierCont),
            calendar: calendar
        )

        _ = try creeazaHabit(in: gestionarDemo)
        XCTAssertTrue(gestionarCont.stare.obiceiuri.isEmpty)

        _ = try creeazaHabit(in: gestionarCont)

        let demoReincarcat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisierDemo),
            calendar: calendar
        )
        let contReincarcat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisierCont),
            calendar: calendar
        )

        XCTAssertEqual(demoReincarcat.stare.obiceiuri.count, 1)
        XCTAssertEqual(contReincarcat.stare.obiceiuri.count, 1)
        XCTAssertNotEqual(
            demoReincarcat.stare.obiceiuri.first?.id,
            contReincarcat.stare.obiceiuri.first?.id
        )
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
        let snapshotZiEditare = try XCTUnwrap(gestionar.instantaneu(pentru: data("2026-11-17T12:00:00Z")))
        let intrareZiEditare = try XCTUnwrap(snapshotZiEditare.intrari.first { $0.obiceiID == id })
        XCTAssertEqual(intrareZiEditare.nume, "Citit")
        XCTAssertEqual(intrareZiEditare.obiectiv, 30)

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
        let ziTest = data("2026-11-16T12:00:00Z")
        let (gestionar, fisier) = try creeazaGestionar(data: { ziTest })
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
            calendar: calendar,
            dataCurenta: { ziTest }
        )
        XCTAssertFalse(reincarcat.stare.obiceiuri.first?.esteActiv ?? true)
        XCTAssertTrue(reincarcat.obiceiuriActive.contains { $0.id == altID })
        XCTAssertEqual(reincarcat.completari(pentru: id), completariInitiale)
    }

    func testReactivareaRestaureazaObiceiulFaraPierdereaProgresului() throws {
        let ziTest = data("2026-11-16T12:00:00Z")
        let (gestionar, fisier) = try creeazaGestionar(data: { ziTest })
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
            calendar: calendar,
            dataCurenta: { ziTest }
        )
        XCTAssertTrue(reincarcat.stare.obiceiuri.first?.esteActiv ?? false)
        XCTAssertEqual(reincarcat.completari(pentru: id), completariInitiale)
    }

    func testStergereaPastreazaIstoriculSiNuAfecteazaAlteObiceiuri() throws {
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
        let completariSterse = gestionar.completari(pentru: idSters)

        XCTAssertNil(eroare(gestionar.stergeObicei(idSters)))
        XCTAssertFalse(gestionar.stare.obiceiuri.contains { $0.id == idSters })
        XCTAssertEqual(gestionar.completari(pentru: idSters), completariSterse)
        XCTAssertEqual(gestionar.completari(pentru: idPastrat), completariPastrate)
        XCTAssertEqual(gestionar.instantaneu(pentru: data("2026-11-16T12:00:00Z"))?.intrari.first(where: { $0.obiceiID == idSters })?.nume, "Citit")

        let reincarcat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { acum }
        )
        XCTAssertFalse(reincarcat.stare.obiceiuri.contains { $0.id == idSters })
        XCTAssertTrue(reincarcat.stare.obiceiuri.contains { $0.id == idPastrat })
        XCTAssertEqual(reincarcat.completari(pentru: idPastrat), completariPastrate)
        XCTAssertEqual(reincarcat.completari(pentru: idSters), completariSterse)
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
        let ziCompletare = completare.zi
        let intrare = IntrareInstantaneuZi(
            obiceiID: obicei.id,
            nume: obicei.nume,
            tip: obicei.tip,
            obiectiv: obicei.obiectiv,
            unitate: obicei.unitate,
            frecventa: obicei.frecventa,
            rezultat: .completat
        )
        let stareInitiala = StareObiceiuri(
            obiceiuri: [obicei],
            completari: [completare],
            instantaneeZilnice: [InstantaneuZi(zi: ziCompletare, intrari: [intrare], esteFinalizat: true)],
            pozitiiCladiri: [PozitieCladireObicei(obiceiID: obicei.id, x: 0.3, y: 0.4)]
        )
        let gestionar = GestionarObiceiuri(
            depozit: DepozitCuSalvareEsuata(stare: stareInitiala),
            calendar: calendar,
            dataCurenta: { self.data("2026-11-16T12:00:00Z") }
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

    func testMigreazaCompletariVechiInSnapshotFaraAInventaContext() throws {
        let obicei = Obicei(
            nume: "Citit",
            obiectiv: 20,
            unitate: .minute,
            frecventa: .zilnica,
            dataCrearii: data("2026-11-10T12:00:00Z")
        )
        let completare = CompletareObicei(
            obiceiID: obicei.id,
            zi: ZiCalendaristica(data: data("2026-11-16T12:00:00Z"), calendar: calendar)
        )
        let director = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: director, withIntermediateDirectories: true)
        let fisier = director.appendingPathComponent("obiceiuri.json")
        let continut = try StocareObiceiuriJSON.codifica(StareObiceiuri(obiceiuri: [obicei], completari: [completare]))
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: continut) as? [String: Any])
        json.removeValue(forKey: "instantaneeZilnice")
        json.removeValue(forKey: "pozitiiCladiri")
        try JSONSerialization.data(withJSONObject: json).write(to: fisier)

        let gestionar = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { self.data("2026-11-17T12:00:00Z") }
        )

        let instantaneu = try XCTUnwrap(gestionar.instantaneu(pentru: completare.zi))
        let intrare = try XCTUnwrap(instantaneu.intrari.first)
        XCTAssertEqual(intrare.obiceiID, obicei.id)
        XCTAssertEqual(intrare.rezultat, .completat)
        XCTAssertNil(intrare.nume)
        XCTAssertNil(intrare.obiectiv)
        XCTAssertEqual(gestionar.stare.pozitiiCladiri.count, 1)

        let reinitializat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { self.data("2026-11-17T12:00:00Z") }
        )
        XCTAssertEqual(reinitializat.stare.instantaneeZilnice.count, 2)
        XCTAssertEqual(reinitializat.stare.completari, [completare])
    }

    func testRelansareaReconciliazaZileleDeLaUltimulSnapshotComplet() throws {
        var acum = data("2026-11-16T12:00:00Z")
        let (gestionar, fisier) = try creeazaGestionar(data: { acum })
        let id = try creeazaHabit(in: gestionar)

        acum = data("2026-11-21T12:00:00Z")
        let relansat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { acum }
        )

        for zi in 16...20 {
            let dataZi = data("2026-11-\(zi)T12:00:00Z")
            let rezultat = relansat.instantaneu(pentru: dataZi)?.intrari.first(where: { $0.obiceiID == id })?.rezultat
            XCTAssertEqual(rezultat, .ratat)
        }
        XCTAssertEqual(relansat.rezultatAstazi(pentru: id), .inAsteptare)
        XCTAssertEqual(relansat.progres(pentru: id)?.abateriConsecutive, 5)
    }

    func testStergereaPastreazaSnapshoturileSiCompletareaIstorica() throws {
        let acum = data("2026-11-16T12:00:00Z")
        let (gestionar, fisier) = try creeazaGestionar(data: { acum })
        let id = try creeazaHabit(in: gestionar)
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))

        XCTAssertNil(eroare(gestionar.stergeObicei(id)))
        XCTAssertEqual(gestionar.stare.completari.count, 1)
        XCTAssertEqual(gestionar.instantaneu(pentru: acum)?.intrari.first?.nume, "Citit")
        XCTAssertEqual(gestionar.instantaneu(pentru: acum)?.intrari.first?.rezultat, .completat)

        let relansat = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { acum }
        )
        XCTAssertEqual(relansat.stare.completari.count, 1)
        XCTAssertEqual(relansat.instantaneu(pentru: acum)?.intrari.first?.obiceiID, id)
    }

    func testRezultatulNegativEsteIdempotentSiActualizeazaBossul() throws {
        var acum = data("2026-11-16T12:00:00Z")
        let (gestionar, _) = try creeazaGestionar(data: { acum })
        let id = try creeazaHabit(in: gestionar, tip: .negativ)

        XCTAssertTrue(gestionar.marcheazaRezultat(.evitat, pentru: id))
        XCTAssertTrue(gestionar.marcheazaRezultat(.evitat, pentru: id))
        XCTAssertEqual(gestionar.stare.instantaneeZilnice.flatMap(\.evenimenteRPG).count, 1)
        XCTAssertEqual(gestionar.boss(pentru: id)?.puncteViata, 98)

        acum = data("2026-11-17T12:00:00Z")
        XCTAssertTrue(gestionar.marcheazaRezultat(.abatere, pentru: id))
        XCTAssertEqual(gestionar.boss(pentru: id)?.puncteViata, 100)
        XCTAssertTrue(gestionar.marcheazaRezultat(.inAsteptare, pentru: id))
        XCTAssertEqual(gestionar.boss(pentru: id)?.puncteViata, 98)

        acum = data("2026-11-18T12:00:00Z")
        XCTAssertTrue(gestionar.marcheazaRezultat(.evitat, pentru: id))
        acum = data("2026-11-19T12:00:00Z")
        XCTAssertTrue(gestionar.marcheazaRezultat(.evitat, pentru: id))
        XCTAssertEqual(gestionar.boss(pentru: id)?.puncteViata, 95)
    }

    func testViataBossuluiRespectaCurbaMilestoneurilor() throws {
        let inceput = data("2026-01-01T12:00:00Z")
        let obicei = Obicei(
            nume: "Reducerea fumatului",
            tip: .negativ,
            obiectiv: 1,
            unitate: .sesiuni,
            frecventa: .zilnica,
            dataCrearii: inceput
        )
        let instantanee = try (0..<150).map { offset -> InstantaneuZi in
            let zi = try XCTUnwrap(calendar.date(byAdding: .day, value: offset, to: inceput))
            return InstantaneuZi(
                zi: ZiCalendaristica(data: zi, calendar: calendar),
                intrari: [
                    IntrareInstantaneuZi(
                        obiceiID: obicei.id,
                        tip: .negativ,
                        rezultat: .evitat
                    )
                ]
            )
        }
        let stare = StareObiceiuri(obiceiuri: [obicei], instantaneeZilnice: instantanee)
        let valoriAsteptate = [(3, 95), (7, 85), (14, 70), (30, 45), (66, 15), (150, 0)]

        for (zile, viata) in valoriAsteptate {
            let dataTest = try XCTUnwrap(calendar.date(byAdding: .day, value: zile - 1, to: inceput))
            XCTAssertEqual(MotorProgresObicei.boss(pentru: obicei, in: stare, la: dataTest, calendar: calendar).puncteViata, viata)
        }
    }

    func testCompletareaPozitivaEmiteMilestoneIdempotentSiIlRetrageLaAnulare() throws {
        var acum = data("2026-11-16T12:00:00Z")
        let (gestionar, _) = try creeazaGestionar(data: { acum })
        let id = try creeazaHabit(in: gestionar)

        for zi in 16...18 {
            acum = data("2026-11-\(zi)T12:00:00Z")
            XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        }
        XCTAssertEqual(gestionar.stare.instantaneeZilnice.flatMap(\.evenimenteRPG).filter { $0.tip == .pragAtins }.count, 1)

        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: false))
        XCTAssertEqual(gestionar.stare.instantaneeZilnice.flatMap(\.evenimenteRPG).filter { $0.tip == .pragAtins }.count, 0)
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        XCTAssertEqual(gestionar.stare.instantaneeZilnice.flatMap(\.evenimenteRPG).filter { $0.tip == .pragAtins }.count, 1)
    }

    func testPozitiileCladirilorNuSeSuprapunDupaStergereaUneiCladiri() throws {
        let (gestionar, _) = try creeazaGestionar()
        let primulID = try creeazaHabit(in: gestionar, categorie: .invatare)
        let alDoileaID = try creeazaHabit(in: gestionar, categorie: .activitateFizica)
        _ = try creeazaHabit(in: gestionar, categorie: .sanatate)

        XCTAssertEqual(gestionar.stare.pozitiiCladiri.first { $0.obiceiID == primulID }?.tipCladire, .biblioteca)
        XCTAssertEqual(gestionar.stare.pozitiiCladiri.first { $0.obiceiID == alDoileaID }?.tipCladire, .arena)
        XCTAssertNil(eroare(gestionar.stergeObicei(alDoileaID)))
        _ = try creeazaHabit(in: gestionar, categorie: .creativitate)

        let pozitii = gestionar.stare.pozitiiCladiri.map { ($0.x, $0.y) }
        XCTAssertEqual(Set(pozitii.map { "\($0.0),\($0.1)" }).count, pozitii.count)
    }

    func testObiectivulSaptamanalEsteEvaluatCaPerioadaFaraPenalizariZilnice() throws {
        var acum = data("2026-11-16T12:00:00Z")
        let (gestionar, _) = try creeazaGestionar(data: { acum })
        let id = try creeazaHabit(in: gestionar, frecventa: .saptamanala(sesiuniTinta: 2))

        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        acum = data("2026-11-23T12:00:00Z")
        gestionar.finalizeazaZileAnterioare(panaLa: acum)

        let instantaneu = try XCTUnwrap(gestionar.instantaneu(pentru: data("2026-11-16T12:00:00Z")))
        let intrare = try XCTUnwrap(instantaneu.intrari.first)
        XCTAssertEqual(intrare.rezultat, .completat)
        XCTAssertEqual(intrare.rezultatSaptamanal, .ratat)
        XCTAssertEqual(gestionar.progres(pentru: id)?.abateriConsecutive, 1)
    }

    func testPragurileCladiriiSePastreazaLaOAbatereSiSeDegradeazaDupaDouaZile() throws {
        var acum = data("2026-11-16T12:00:00Z")
        let (gestionar, fisier) = try creeazaGestionar(data: { acum })
        let id = try creeazaHabit(in: gestionar)
        let idSuport = try creeazaHabit(in: gestionar)

        for zi in 0..<3 {
            acum = data("2026-11-\(16 + zi)T12:00:00Z")
            XCTAssertTrue(gestionar.seteazaCompletarea(pentru: id, esteCompletat: true))
        }
        XCTAssertEqual(gestionar.progres(pentru: id)?.nivelCladire, 1)
        XCTAssertEqual(gestionar.progres(pentru: id)?.progresCurent, 3)

        acum = data("2026-11-19T12:00:00Z")
        XCTAssertTrue(gestionar.seteazaCompletarea(pentru: idSuport, esteCompletat: true))
        let ziuaUrmatoare = data("2026-11-20T12:00:00Z")
        let managerZiuaUrmatoare = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { ziuaUrmatoare }
        )
        XCTAssertEqual(managerZiuaUrmatoare.progres(pentru: id)?.nivelCladire, 1)

        XCTAssertTrue(managerZiuaUrmatoare.seteazaCompletarea(pentru: idSuport, esteCompletat: true))
        let ziuaDupaDouaAbateri = data("2026-11-21T12:00:00Z")
        let managerDupaDouaAbateri = GestionarObiceiuri(
            depozit: StocareObiceiuriJSON(fisier: fisier),
            calendar: calendar,
            dataCurenta: { ziuaDupaDouaAbateri }
        )
        XCTAssertEqual(managerDupaDouaAbateri.progres(pentru: id)?.abateriConsecutive, 2)
        XCTAssertEqual(managerDupaDouaAbateri.progres(pentru: id)?.nivelCladire, 0)
        XCTAssertTrue(managerDupaDouaAbateri.seteazaCompletarea(pentru: id, esteCompletat: true))
        XCTAssertEqual(managerDupaDouaAbateri.progres(pentru: id)?.nivelCladire, 1)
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
        frecventa: FrecventaObicei = .zilnica,
        tip: TipObicei = .pozitiv,
        categorie: CategorieObicei? = nil
    ) throws -> UUID {
        let rezultat = gestionar.creeazaObicei(
            nume: "Citit",
            obiectiv: 30,
            unitate: .minute,
            frecventa: frecventa,
            categorie: categorie,
            tip: tip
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
