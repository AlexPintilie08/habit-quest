import Foundation
import XCTest
@testable import MotorObiceiuri

@MainActor
final class ExperientaHabitQuestTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    func testCompletareaZilnicaAcordaXPDoarPentruSuccesValid() {
        let calendar = calendar
        let azi = data(11, calendar: calendar)
        let obicei = creeazaObicei(frecventa: .zilnica, calendar: calendar)
        let rezultate: [(Int, RezultatObiceiZi)] = [
            (7, .completat), (8, .ratat), (9, .necunoscut), (10, .pauza), (11, .inAsteptare)
        ]
        let stare = StareObiceiuri(
            obiceiuri: [obicei],
            completari: rezultate.map { completare(obicei, zi: $0.0, calendar: calendar) },
            instantaneeZilnice: rezultate.map { instantaneu(obicei, zi: $0.0, rezultat: $0.1, calendar: calendar) }
        )

        let progres = MotorExperientaObiceiuri.calculeaza(din: stare, la: azi, calendar: calendar)

        XCTAssertEqual(progres.first?.perioadeReusite, 1)
        XCTAssertEqual(progres.first?.experientaHabit, 10)
    }

    func testProgresulHabiturilorRamaneIndependent() {
        let calendar = calendar
        let azi = data(11, calendar: calendar)
        let citit = creeazaObicei(categorie: .invatare, calendar: calendar)
        let miscare = creeazaObicei(categorie: .activitateFizica, calendar: calendar)
        let stare = StareObiceiuri(
            obiceiuri: [citit, miscare],
            completari: (1...7).map { completare(citit, zi: $0, calendar: calendar) }
                + (5...7).map { completare(miscare, zi: $0, calendar: calendar) }
        )

        let progres = MotorExperientaObiceiuri.calculeaza(din: stare, la: azi, calendar: calendar)

        XCTAssertEqual(progres.first { $0.obiceiID == citit.id }?.experientaHabit, 70)
        XCTAssertEqual(progres.first { $0.obiceiID == miscare.id }?.experientaHabit, 30)
        XCTAssertEqual(progres.first { $0.obiceiID == citit.id }?.evenimenteMilestone.reduce(0) { $0 + $1.xpPersonaj }, 150)
        XCTAssertEqual(progres.first { $0.obiceiID == miscare.id }?.evenimenteMilestone.reduce(0) { $0 + $1.xpPersonaj }, 50)
    }

    func testObiectivSaptamanalPozitivAcordaXPOSinguraDataPeSaptamana() {
        let calendar = calendar
        let obicei = creeazaObicei(frecventa: .saptamanala(sesiuniTinta: 3), calendar: calendar)
        let zile = [7, 8, 9]
        let completari = zile.flatMap { zi in
            [completare(obicei, zi: zi, calendar: calendar), completare(obicei, zi: zi, calendar: calendar)]
        }
        let stare = StareObiceiuri(
            obiceiuri: [obicei],
            completari: completari,
            instantaneeZilnice: zile.map {
                instantaneu(obicei, zi: $0, rezultat: .completat, calendar: calendar)
            }
        )

        let progres = MotorExperientaObiceiuri.calculeaza(
            din: stare,
            la: data(11, calendar: calendar),
            calendar: calendar
        )

        XCTAssertEqual(progres.first?.perioadeReusite, 1)
        XCTAssertEqual(progres.first?.experientaHabit, 10)

    }

    func testObiectivSaptamanalIncompletNuAcordaXP() {
        let calendar = calendar
        let obicei = creeazaObicei(frecventa: .saptamanala(sesiuniTinta: 3), calendar: calendar)
        let zile = [7, 8]
        let stare = StareObiceiuri(
            obiceiuri: [obicei],
            completari: zile.map { completare(obicei, zi: $0, calendar: calendar) },
            instantaneeZilnice: zile.map {
                instantaneu(obicei, zi: $0, rezultat: .completat, calendar: calendar)
            }
        )

        let progres = MotorExperientaObiceiuri.calculeaza(
            din: stare,
            la: data(11, calendar: calendar),
            calendar: calendar
        )

        XCTAssertEqual(progres.first?.perioadeReusite, 0)
        XCTAssertEqual(progres.first?.experientaHabit, 0)
    }

    func testObiceiulNegativAcordaXPDoarPentruEvitare() {
        let calendar = calendar
        let obicei = creeazaObicei(tip: .negativ, frecventa: .zilnica, calendar: calendar)
        let rezultate: [(Int, RezultatObiceiZi)] = [
            (7, .evitat), (8, .abatere), (9, .necunoscut), (10, .pauza), (11, .inAsteptare)
        ]
        let stare = StareObiceiuri(
            obiceiuri: [obicei],
            instantaneeZilnice: rezultate.map {
                instantaneu(obicei, zi: $0.0, rezultat: $0.1, calendar: calendar)
            }
        )

        let progres = MotorExperientaObiceiuri.calculeaza(
            din: stare,
            la: data(11, calendar: calendar),
            calendar: calendar
        )

        XCTAssertEqual(progres.first?.perioadeReusite, 1)
        XCTAssertEqual(progres.first?.experientaHabit, 10)

        var nereusita = stare
        let ziFinala = ZiCalendaristica(data: data(7, calendar: calendar), calendar: calendar)
        nereusita.instantaneeZilnice.removeAll { $0.zi == ziFinala }
        XCTAssertEqual(
            MotorExperientaObiceiuri.calculeaza(
                din: nereusita,
                la: data(11, calendar: calendar),
                calendar: calendar
            ).first?.experientaHabit,
            0
        )
    }

    func testObiectivSaptamanalNegativAcordaXPLaNumarulTintitDeEvitari() {
        let calendar = calendar
        let obicei = creeazaObicei(
            tip: .negativ,
            frecventa: .saptamanala(sesiuniTinta: 2),
            calendar: calendar
        )
        let zile = [7, 8, 9]
        let rezultate: [RezultatObiceiZi] = [.evitat, .abatere, .evitat]
        let stare = StareObiceiuri(
            obiceiuri: [obicei],
            instantaneeZilnice: zip(zile, rezultate).map {
                instantaneu(obicei, zi: $0.0, rezultat: $0.1, calendar: calendar)
            }
        )

        let progres = MotorExperientaObiceiuri.calculeaza(
            din: stare,
            la: data(11, calendar: calendar),
            calendar: calendar
        )

        XCTAssertEqual(progres.first?.perioadeReusite, 1)
        XCTAssertEqual(progres.first?.experientaHabit, 10)

        var nereusita = stare
        let ziFinala = ZiCalendaristica(data: data(9, calendar: calendar), calendar: calendar)
        nereusita.instantaneeZilnice.removeAll { $0.zi == ziFinala }
        XCTAssertEqual(
            MotorExperientaObiceiuri.calculeaza(
                din: nereusita,
                la: data(11, calendar: calendar),
                calendar: calendar
            ).first?.experientaHabit,
            0
        )
    }

    func testPraguriHabitXPRecompenseSiFamiliaCosmeticaSuntDeterministe() {
        let calendar = calendar
        let azi = data(11, calendar: calendar)
        let inceput = calendar.date(byAdding: .day, value: -149, to: azi)!
        let prima = Obicei(
            nume: "Citit",
            tip: .pozitiv,
            categorie: .invatare,
            obiectiv: 1,
            unitate: .minute,
            frecventa: .zilnica,
            dataCrearii: inceput
        )
        let completariPrima = (0..<150).map { offset in
            let zi = calendar.date(byAdding: .day, value: offset, to: inceput)!
            return CompletareObicei(
                obiceiID: prima.id,
                zi: ZiCalendaristica(data: zi, calendar: calendar)
            )
        }
        let stare = StareObiceiuri(obiceiuri: [prima], completari: completariPrima)

        let progres = MotorExperientaObiceiuri.calculeaza(din: stare, la: azi, calendar: calendar)
        let progresPrima = progres.first { $0.obiceiID == prima.id }
        let evenimente = progresPrima?.evenimenteMilestone ?? []

        XCTAssertEqual(progresPrima?.perioadeReusite, 150)
        XCTAssertEqual(progresPrima?.experientaHabit, 1_500)
        XCTAssertEqual(progresPrima?.nivel, 6)
        XCTAssertEqual(evenimente.map(\.xpPersonaj), [50, 100, 200, 400, 800, 1_600])
        XCTAssertEqual(Set(evenimente.map(\.id)).count, 6)
        XCTAssertEqual(
            evenimente.map { calendar.startOfDay(for: $0.data) },
            ConfiguratieExperientaHabitQuest.praguriHabit.map {
                calendar.startOfDay(for: calendar.date(byAdding: .day, value: $0.reusiteNecesare - 1, to: inceput)!)
            }
        )
        XCTAssertEqual(evenimente.first?.familieCosmetica, .mage)
        XCTAssertEqual(CategorieObicei.activitateFizica.familieCosmetica, .paladin)
    }

    func testCurbaNiveluluiCharacterEsteProgresiva() {
        XCTAssertEqual(ConfiguratieExperientaHabitQuest.nivelPersonaj(pentru: 99).nivel, 1)
        XCTAssertEqual(ConfiguratieExperientaHabitQuest.nivelPersonaj(pentru: 100).nivel, 2)
        XCTAssertEqual(ConfiguratieExperientaHabitQuest.nivelPersonaj(pentru: 249).nivel, 2)
        XCTAssertEqual(ConfiguratieExperientaHabitQuest.nivelPersonaj(pentru: 250).nivel, 3)
        XCTAssertEqual(ConfiguratieExperientaHabitQuest.nivelPersonaj(pentru: 450).nivel, 4)
    }

    func testProgresiaDemoPoateFiDerivataDinIstoric() {
        let calendar = calendar
        let azi = data(11, calendar: calendar)
        let stare = GeneratorProfilDemo.genereaza(dataCurenta: azi, calendar: calendar)
        let progres = MotorExperientaObiceiuri.calculeaza(din: stare, la: azi, calendar: calendar)
        let evenimente = progres.flatMap(\.evenimenteMilestone)
        let experientaPersonaj = evenimente.reduce(0) { $0 + $1.xpPersonaj }

        let nivelPersonaj = ConfiguratieExperientaHabitQuest.nivelPersonaj(pentru: experientaPersonaj)

        XCTAssertEqual(progres.count, 16)
        XCTAssertEqual(progres.reduce(0) { $0 + $1.experientaHabit }, 7_140)
        XCTAssertEqual(experientaPersonaj, 10_600)
        XCTAssertEqual(nivelPersonaj.nivel, 20)
        XCTAssertEqual(nivelPersonaj.xpInNivel, 150)
        XCTAssertEqual(nivelPersonaj.xpUrmatorulNivel, 1_050)
    }

    func testXPulEsteIzolatIntreProfiluriLocale() throws {
        let calendar = calendar
        let azi = data(11, calendar: calendar)
        let obicei = creeazaObicei(calendar: calendar)
        let zile = [9, 10, 11]
        let stare = StareObiceiuri(
            obiceiuri: [obicei],
            completari: zile.map { completare(obicei, zi: $0, calendar: calendar) },
            instantaneeZilnice: zile.map {
                instantaneu(obicei, zi: $0, rezultat: .completat, calendar: calendar)
            }
        )
        let numeDemo = "ExperientaDemo-\(UUID().uuidString)"
        let numeCont = "ExperientaCont-\(UUID().uuidString)"
        let defaultsDemo = try XCTUnwrap(UserDefaults(suiteName: numeDemo))
        let defaultsCont = try XCTUnwrap(UserDefaults(suiteName: numeCont))
        defer {
            defaultsDemo.removePersistentDomain(forName: numeDemo)
            defaultsCont.removePersistentDomain(forName: numeCont)
        }

        let motorDemo = MotorProgresie(defaults: defaultsDemo, calendar: calendar, dataCurenta: { azi })
        motorDemo.reconciliaza(cu: stare, la: azi)
        let motorCont = MotorProgresie(defaults: defaultsCont, calendar: calendar, dataCurenta: { azi })

        XCTAssertEqual(motorDemo.raport.experientaTotala, 50)
        XCTAssertEqual(motorCont.raport.experientaTotala, 0)
        XCTAssertTrue(motorCont.evenimenteMilestoneObicei.isEmpty)
    }

    func testMigrareaIgnoraXPulVechiSiToggleNuMultiplicaRecompensele() throws {
        let calendar = calendar
        let azi = data(11, calendar: calendar)
        let obicei = creeazaObicei(categorie: .sanatate, calendar: calendar)
        let zile = [9, 10, 11]
        let stareObiceiuri = StareObiceiuri(
            obiceiuri: [obicei],
            completari: zile.map { completare(obicei, zi: $0, calendar: calendar) },
            instantaneeZilnice: zile.map {
                instantaneu(obicei, zi: $0, rezultat: .completat, calendar: calendar)
            }
        )

        var stareVeche = StareProgresie()
        stareVeche.evenimenteCompletare = [
            EvenimentCompletare(
                id: "legacy-completion",
                zi: ZiCalendaristica(data: azi, calendar: calendar),
                xp: 999,
                categorie: nil,
                esteActiv: true
            )
        ]
        stareVeche.recompenseMisiuni = [
            RecompensaMisiune(id: "journey-25", xp: 9_999, resurse: ResurseProgresie(aur: 5), data: azi)
        ]

        let numeDomeniu = "ExperientaHabitQuest-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: numeDomeniu))
        defer { defaults.removePersistentDomain(forName: numeDomeniu) }
        defaults.set(try JSONEncoder().encode(stareVeche), forKey: MotorProgresie.cheiePersistenta)

        let motor = MotorProgresie(defaults: defaults, calendar: calendar, dataCurenta: { azi })
        motor.reconciliaza(cu: stareObiceiuri, la: azi)
        XCTAssertEqual(motor.raport.experientaTotala, 50)
        XCTAssertEqual(motor.starePersistenta.versiuneExperienta, ConfiguratieExperientaHabitQuest.versiune)
        XCTAssertEqual(motor.evenimenteMilestoneObicei.filter(\.esteActiv).count, 1)

        let reincarcat = MotorProgresie(defaults: defaults, calendar: calendar, dataCurenta: { azi })
        reincarcat.reconciliaza(cu: stareObiceiuri, la: azi)
        XCTAssertEqual(reincarcat.raport.experientaTotala, 50)
        XCTAssertEqual(Set(reincarcat.evenimenteMilestoneObicei.map(\.id)).count, 1)

        var douaReusite = stareObiceiuri
        douaReusite.completari.removeLast()
        douaReusite.instantaneeZilnice.removeLast()
        reincarcat.reconciliaza(cu: douaReusite, la: azi)
        XCTAssertEqual(reincarcat.raport.experientaTotala, 0)
        XCTAssertEqual(reincarcat.evenimenteMilestoneObicei.filter(\.esteActiv).count, 0)

        reincarcat.reconciliaza(cu: stareObiceiuri, la: azi)
        XCTAssertEqual(reincarcat.raport.experientaTotala, 50)
        XCTAssertEqual(Set(reincarcat.evenimenteMilestoneObicei.map(\.id)).count, 1)
    }

    private func creeazaObicei(
        tip: TipObicei = .pozitiv,
        categorie: CategorieObicei? = nil,
        frecventa: FrecventaObicei = .zilnica,
        calendar: Calendar
    ) -> Obicei {
        Obicei(
            nume: "Obicei test",
            tip: tip,
            categorie: categorie,
            obiectiv: 1,
            unitate: frecventa == .zilnica ? .minute : .sesiuni,
            frecventa: frecventa,
            dataCrearii: data(1, calendar: calendar)
        )
    }

    private func completare(_ obicei: Obicei, zi: Int, calendar: Calendar) -> CompletareObicei {
        CompletareObicei(
            obiceiID: obicei.id,
            zi: ZiCalendaristica(data: data(zi, calendar: calendar), calendar: calendar)
        )
    }

    private func instantaneu(
        _ obicei: Obicei,
        zi: Int,
        rezultat: RezultatObiceiZi,
        calendar: Calendar
    ) -> InstantaneuZi {
        let data = data(zi, calendar: calendar)
        return InstantaneuZi(
            zi: ZiCalendaristica(data: data, calendar: calendar),
            intrari: [
                IntrareInstantaneuZi(
                    obiceiID: obicei.id,
                    nume: obicei.nume,
                    tip: obicei.tip,
                    obiectiv: obicei.obiectiv,
                    unitate: obicei.unitate,
                    frecventa: obicei.frecventa,
                    categorie: obicei.categorie,
                    rezultat: rezultat
                )
            ]
        )
    }

    private func data(_ zi: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: zi))!
    }
}
