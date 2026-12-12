import Foundation
import MotorObiceiuri
import Observation
import Supabase

enum StareSincronizareSupabase: Equatable {
    case inactiva
    case seSincronizeaza
    case sincronizata(Date)
    case offline
    case inAsteptare
    case importLocalNecesara
    case conflict
    case eroare

    var titlu: String {
        switch self {
        case .inactiva: "Sincronizare indisponibilă"
        case .seSincronizeaza: "Se sincronizează"
        case .sincronizata: "Sincronizat"
        case .offline: "Offline"
        case .inAsteptare: "Modificări în așteptare"
        case .importLocalNecesara: "Confirmă importul local"
        case .conflict: "Conflict de sincronizare"
        case .eroare: "Eroare de sincronizare"
        }
    }

    var simbol: String {
        switch self {
        case .inactiva: "icloud.slash"
        case .seSincronizeaza: "arrow.triangle.2.circlepath.icloud"
        case .sincronizata: "checkmark.icloud"
        case .offline: "wifi.slash"
        case .inAsteptare, .importLocalNecesara: "arrow.up.icloud"
        case .conflict: "exclamationmark.icloud"
        case .eroare: "xmark.icloud"
        }
    }
}

@MainActor
@Observable
final class SincronizareSupabase {
    private(set) var stare: StareSincronizareSupabase = .inactiva
    private(set) var numarConflicte = 0
    private(set) var coduriObiecteDetinute: Set<String> = []

    @ObservationIgnored private let client: SupabaseClient
    @ObservationIgnored private let profil: ProfilLocalHabitQuest
    @ObservationIgnored private let utilizatorID: UUID
    @ObservationIgnored private let gestionar: GestionarObiceiuri
    @ObservationIgnored private var jurnal: JurnalSincronizare
    @ObservationIgnored private var canal: RealtimeChannelV2?
    @ObservationIgnored private var sarciniRealtime: [Task<Void, Never>] = []
    @ObservationIgnored private var sincronizareInCurs = false
    @ObservationIgnored private var cereAltaSincronizare = false
    @ObservationIgnored private var sarcinaSincronizare: Task<Void, Never>?
    @ObservationIgnored private var identificatorSarcinaSincronizare: UUID?
    @ObservationIgnored private var stareAplicataDinCloud: StareObiceiuri?
    @ObservationIgnored private var aplicatiaEsteActiva = false
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var retryID = UUID()
    @ObservationIgnored private var numarIncercari = 0
    @ObservationIgnored private var realtimeTrebuieRepornit = false
    @ObservationIgnored private var observatorPreferinte: NSObjectProtocol?
    @ObservationIgnored private var preferinteObservate: PreferinteProfil?
    @ObservationIgnored private var aplicaPreferinteDinCloud = false
    @ObservationIgnored private var aplicaPersonajDinCloud: ((Personaj) -> Void)?
    @ObservationIgnored private var personajAplicatDinCloud: Personaj?

    init?(profil: ProfilLocalHabitQuest, gestionar: GestionarObiceiuri, client: SupabaseClient? = ConfiguratieSupabase.client) {
        guard !profil.esteDemo,
              let client,
              let utilizatorID = UUID(uuidString: profil.identificator)
        else { return nil }

        self.client = client
        self.profil = profil
        self.utilizatorID = utilizatorID
        self.gestionar = gestionar
        jurnal = JurnalSincronizare.incarca(din: profil.defaults)
        coduriObiecteDetinute = Set(profil.defaults.stringArray(forKey: CheiCacheCosmetice.inventar) ?? [])
        preferinteObservate = PreferinteProfil(defaults: profil.defaults)
        ascultaPreferinteleLocale()
        actualizeazaStareaDinJurnal()
    }

    var dataUltimeiSincronizari: Date? { jurnal.ultimaSincronizare }
    var necesitaImportLocal: Bool { jurnal.importLocalNecesara }
    var areConflicte: Bool { !jurnal.conflicte.isEmpty }

    func porneste() {
        aplicatiaEsteActiva = true
        ascultaPreferinteleLocale()
        programeazaSincronizarea()
        Task { await pornesteRealtime() }
    }

    func opreste() {
        aplicatiaEsteActiva = false
        anuleazaRetry()
        cereAltaSincronizare = false
        sarcinaSincronizare?.cancel()
        sarcinaSincronizare = nil
        identificatorSarcinaSincronizare = nil
        sarciniRealtime.forEach { $0.cancel() }
        sarciniRealtime.removeAll()
        if let observatorPreferinte {
            NotificationCenter.default.removeObserver(observatorPreferinte)
            self.observatorPreferinte = nil
        }
        guard let canal else { return }
        self.canal = nil
        Task { await client.removeChannel(canal) }
    }

    func observaSchimbareaLocala(_ stareLocala: StareObiceiuri) {
        if let stareAplicataDinCloud, stareAplicataDinCloud == stareLocala {
            self.stareAplicataDinCloud = nil
            return
        }
        guard normalizeaza(stareLocala) != jurnal.stareConfirmata else { return }
        programeazaSincronizarea()
    }

    func seteazaAplicareaPersonajului(_ aplica: @escaping (Personaj) -> Void) {
        aplicaPersonajDinCloud = aplica
    }

    func observaSchimbareaLocalaPersonaj(_ personaj: Personaj) {
        if let personajAplicatDinCloud {
            self.personajAplicatDinCloud = nil
            if personajAplicatDinCloud == personaj { return }
        }
        programeazaSincronizarea()
    }

    func sincronizeazaAcum() {
        programeazaSincronizarea()
    }

    func importaDateleLocale() async {
        guard sesiuneaEsteValida, jurnal.importLocalNecesara else { return }
        do {
            try creeazaBackupLocal()
            let cloud = try await incarcaDateRemote()
            guard sesiuneaEsteValida else { return }
            guard !cloud.areDateAplicatie else {
                stare = .conflict
                return
            }
            jurnal.stareConfirmata = StareObiceiuri()
            actualizeazaReviziile(cu: cloud.reviziile)
            jurnal.importLocalNecesara = false
            jurnal.conflicte.removeAll()
            salveazaJurnal()
            await sincronizeazaAcumSiAsteapta()
        } catch {
            guard !Task.isCancelled else { return }
            seteazaEroare(error)
        }
    }

    func pastreazaDateleDinCloud() async {
        guard sesiuneaEsteValida else { return }
        do {
            let cloud = try await incarcaDateRemote()
            guard sesiuneaEsteValida else { return }
            aplica(cloud.stare)
            await aplicaPreferinteRemote(cloud.preferinte, suprascrie: true)
            let personajLocal = StocarePersonaj.incarca(din: profil.defaults)
            var personajRezolvat = personajPentruPastrareaDatelorIndependente(
                local: personajLocal,
                cloud: cloud.personaj ?? Personaj()
            )
            personajRezolvat = MaparePersonajSincronizare.pastreazaEchipamenteLocaleNedetinute(
                din: personajLocal,
                peste: personajRezolvat,
                coduriDetinute: cloud.coduriDetinute,
                sloturiCatalog: cloud.sloturiCatalog
            )
            aplicaPersonaj(personajRezolvat)
            jurnal.personajConfirmat = cloud.personaj ?? Personaj()
            jurnal.stareConfirmata = normalizeaza(gestionar.stare)
            actualizeazaReviziile(cu: cloud.reviziile)
            jurnal.conflicte.removeAll()
            jurnal.campuriPreferinteInAsteptare.removeAll()
            jurnal.importLocalNecesara = false
            jurnal.loturi.removeAll()
            salveazaJurnal()
            stare = .sincronizata(Date())
            await sincronizeazaAcumSiAsteapta()
        } catch {
            guard !Task.isCancelled else { return }
            seteazaEroare(error)
        }
    }

    func pastreazaDateleAcestuiDispozitiv() async {
        guard sesiuneaEsteValida else { return }
        do {
            let cloud = try await incarcaDateRemote()
            guard sesiuneaEsteValida else { return }
            jurnal.stareConfirmata = cloud.stare
            jurnal.personajConfirmat = cloud.personaj ?? Personaj()
            actualizeazaReviziile(cu: cloud.reviziile)
            jurnal.conflicte.removeAll()
            jurnal.importLocalNecesara = false
            salveazaJurnal()
            await sincronizeazaAcumSiAsteapta()
        } catch {
            guard !Task.isCancelled else { return }
            seteazaEroare(error)
        }
    }

    private func programeazaSincronizarea() {
        guard !profil.esteDemo else { return }
        if sincronizareInCurs {
            cereAltaSincronizare = true
            return
        }
        guard sarcinaSincronizare == nil else { return }
        let id = UUID()
        identificatorSarcinaSincronizare = id
        sarcinaSincronizare = Task { [weak self] in
            guard let self else { return }
            await self.sincronizeazaAcumSiAsteapta()
            if self.identificatorSarcinaSincronizare == id {
                self.sarcinaSincronizare = nil
                self.identificatorSarcinaSincronizare = nil
            }
        }
    }

    private func sincronizeazaAcumSiAsteapta() async {
        if sincronizareInCurs {
            cereAltaSincronizare = true
            return
        }
        sincronizareInCurs = true
        defer { sincronizareInCurs = false }

        repeat {
            cereAltaSincronizare = false
            await ruleazaCicluDeSincronizare()
        } while !Task.isCancelled && cereAltaSincronizare && jurnal.conflicte.isEmpty
    }

    private func ruleazaCicluDeSincronizare() async {
        guard sesiuneaEsteValida else {
            stare = .inactiva
            return
        }
        guard jurnal.conflicte.isEmpty else {
            actualizeazaStareaDinJurnal()
            return
        }

        stare = jurnal.loturi.isEmpty ? .seSincronizeaza : .inAsteptare
        do {
            if !jurnal.loturi.isEmpty {
                guard await trimiteLoturileSalvate() else { return }
            }
            try Task.checkCancellation()

            let cloud = try await incarcaDateRemote()
            try Task.checkCancellation()
            guard sesiuneaEsteValida else { stare = .inactiva; return }
            guard await sincronizeazaProfilSiPreferinte(cu: cloud) else { return }
            guard await sincronizeazaPersonaj(cu: cloud) else { return }
            let local = normalizeaza(gestionar.stare)

            guard let confirmata = jurnal.stareConfirmata else {
                if !cloud.areDateAplicatie && esteGoala(local) {
                    jurnal.stareConfirmata = cloud.stare
                    actualizeazaReviziile(cu: cloud.reviziile)
                    jurnal.ultimaSincronizare = Date()
                    salveazaJurnal()
                    stare = .sincronizata(jurnal.ultimaSincronizare!)
                    marcheazaConexiuneaReusita()
                } else if esteGoala(local) && cloud.areDateAplicatie {
                    aplica(cloud.stare)
                    jurnal.stareConfirmata = normalizeaza(gestionar.stare)
                    actualizeazaReviziile(cu: cloud.reviziile)
                    jurnal.ultimaSincronizare = Date()
                    salveazaJurnal()
                    stare = .sincronizata(jurnal.ultimaSincronizare!)
                    marcheazaConexiuneaReusita()
                } else if !esteGoala(local) && !cloud.areDateAplicatie {
                    jurnal.importLocalNecesara = true
                    actualizeazaReviziile(cu: cloud.reviziile)
                    salveazaJurnal()
                    stare = .importLocalNecesara
                } else {
                    jurnal.conflicte = ["profil"]
                    numarConflicte = 1
                    salveazaJurnal()
                    stare = .conflict
                }
                return
            }

            let rezultat = imbina(local: local, confirmata: normalizeaza(confirmata), cloud: cloud.stare)
            if gestionar.stare != rezultat.stare {
                aplica(rezultat.stare)
            }
            actualizeazaReviziile(cu: cloud.reviziile)
            jurnal.conflicte = rezultat.conflicte
            numarConflicte = rezultat.conflicte.count

            let stareCurenta = normalizeaza(gestionar.stare)
            let operatii = construiesteOperatii(
                local: stareCurenta,
                cloud: cloud.stare,
                revizii: cloud.reviziile,
                excluse: rezultat.conflicte
            )

            if !operatii.isEmpty {
                jurnal.loturi = imparteInLoturi(operatii)
                salveazaJurnal()
                guard await trimiteLoturileSalvate() else { return }
            }
            try Task.checkCancellation()

            jurnal.stareConfirmata = actualizeazaConfirmata(
                anterioara: confirmata,
                noua: stareCurenta,
                exceptand: jurnal.conflicte
            )
            jurnal.ultimaSincronizare = Date()
            salveazaJurnal()
            actualizeazaStareaDinJurnal()
            marcheazaConexiuneaReusita()
        } catch {
            guard !Task.isCancelled else { return }
            seteazaEroare(error)
        }
    }

    private func trimiteLoturileSalvate() async -> Bool {
        while let lot = jurnal.loturi.first {
            do {
                try Task.checkCancellation()
                guard sesiuneaEsteValida else { stare = .inactiva; return false }
                let rezultat: RezultatLotSincronizare = try await client.rpc(
                    lot.functieRPC,
                    params: ParametriLotSincronizare(lot)
                ).execute().value
                try Task.checkCancellation()
                guard sesiuneaEsteValida else { stare = .inactiva; return false }

                for aplicata in rezultat.aplicate {
                    jurnal.reviziile[cheieRevizie(tip: aplicata.tip, cheie: aplicata.cheie)] = aplicata.revizie
                    if let operatie = lot.pOperations.first(where: {
                        $0.tip == aplicata.tip && $0.cheie == aplicata.cheie
                    }) {
                        confirmaPreferintaSincronizata(operatie)
                    }
                }
                let conflicteDeReconciliat = rezultat.conflicte.filter {
                    ["profile", "preferences", "character", "equipment"].contains($0.tip)
                }
                let conflicteHabit = rezultat.conflicte.filter {
                    !["profile", "preferences", "character", "equipment"].contains($0.tip)
                }
                jurnal.conflicte.formUnion(conflicteHabit.map {
                    cheieRevizie(tip: $0.tip, cheie: $0.cheie)
                })
                jurnal.loturi.removeFirst()
                salveazaJurnal()

                if !conflicteDeReconciliat.isEmpty {
                    jurnal.loturi.removeAll()
                    cereAltaSincronizare = true
                    salveazaJurnal()
                    return false
                }

                if !jurnal.conflicte.isEmpty {
                    numarConflicte = jurnal.conflicte.count
                    jurnal.loturi.removeAll()
                    salveazaJurnal()
                    stare = .conflict
                    return false
                }
            } catch {
                guard !Task.isCancelled else { return false }
                seteazaEroare(error)
                return false
            }
        }
        return true
    }

    private func incarcaDateRemote() async throws -> DateCloud {
        async let obiceiuri: [RandObiceiRemote] = incarcaPagini("habits")
        async let completari: [RandCompletareRemote] = incarcaPagini("habit_completions")
        async let instantanee: [RandInstantaneuRemote] = incarcaPagini("daily_snapshots")
        async let intrari: [RandIntrareInstantaneuRemote] = incarcaPagini("daily_snapshot_entries")
        async let cladiri: [RandCladireRemote] = incarcaPagini("village_buildings")
        async let profiluri: [RandProfilRemote] = incarcaPagini("profiles")
        async let preferinte: [RandPreferinteRemote] = incarcaPagini("profile_preferences")
        async let personaje: [RandPersonajRemote] = incarcaPagini("characters")
        async let echipamente: [RandEchipamentRemote] = incarcaPagini("character_equipment")
        async let inventar: [RandInventarCosmeticRemote] = incarcaPagini("cosmetic_inventory")
        async let catalog: [RandCatalogCosmeticRemote] = incarcaCatalogCosmetic()

        return try await DateCloud(
            obiceiuri: obiceiuri,
            completari: completari,
            instantanee: instantanee,
            intrari: intrari,
            cladiri: cladiri,
            profiluri: profiluri,
            preferinte: preferinte,
            personaje: personaje,
            echipamente: echipamente,
            inventar: inventar,
            catalog: catalog,
            utilizatorID: utilizatorID
        )
    }

    private func sincronizeazaProfilSiPreferinte(cu cloud: DateCloud) async -> Bool {
        await aplicaPreferinteRemote(cloud.preferinte)

        let preferinteLocale = PreferinteProfil(defaults: profil.defaults)
        for camp in jurnal.campuriPreferinteInAsteptare
        where preferinteLocale.valoare(pentru: camp) == cloud.preferinte.valoare(pentru: camp) {
            jurnal.campuriPreferinteInAsteptare.remove(camp)
        }

        var operatii: [OperatieSincronizare] = []
        let cheieProfil = utilizatorID.uuidString.lowercased()
        if jurnal.campuriPreferinteInAsteptare.contains(.numeProfil) {
            let payload = ProfilSyncPayload(numeAfisat: preferinteLocale.numeProfil)
            operatii.append(OperatieSincronizare(
                tip: "profile",
                cheie: cheieProfil,
                revizieDeBaza: cloud.reviziile[cheieRevizie(tip: "profile", cheie: cheieProfil)] ?? 0,
                date: .profil(payload)
            ))
        }

        let campuriAspect = jurnal.campuriPreferinteInAsteptare.subtracting([.numeProfil])
        if !campuriAspect.isEmpty {
            let payload = preferinteLocale.patch(pentru: campuriAspect)
            operatii.append(OperatieSincronizare(
                tip: "preferences",
                cheie: cheieProfil,
                revizieDeBaza: cloud.reviziile[cheieRevizie(tip: "preferences", cheie: cheieProfil)] ?? 0,
                date: .preferinte(payload)
            ))
        }

        guard !operatii.isEmpty else {
            actualizeazaReviziile(cu: cloud.reviziile)
            salveazaJurnal()
            return true
        }

        jurnal.loturi.append(contentsOf: imparteInLoturi(
            operatii,
            functieRPC: "apply_profile_sync_batch"
        ))
        salveazaJurnal()
        return await trimiteLoturileSalvate()
    }

    private func sincronizeazaPersonaj(cu cloud: DateCloud) async -> Bool {
        guard sesiuneaEsteValida else { return false }
        coduriObiecteDetinute = cloud.coduriDetinute
        profil.defaults.set(cloud.coduriDetinute.sorted(), forKey: CheiCacheCosmetice.inventar)
        if let date = try? JSONEncoder().encode(cloud.sloturiCatalog) {
            profil.defaults.set(date, forKey: CheiCacheCosmetice.catalog)
        }
        actualizeazaReviziile(cu: cloud.reviziile)

        let personajLocal = StocarePersonaj.incarca(din: profil.defaults)
        let areConfiguratieLocala = StocarePersonaj.areConfiguratieSalvata(in: profil.defaults)

        if jurnal.personajConfirmat == nil {
            if let personajCloud = cloud.personaj {
                if areConfiguratieLocala,
                   personajLocal != Personaj(),
                   personajLocal != personajCloud {
                    jurnal.personajConfirmat = personajCloud
                    jurnal.conflicte.insert("character:initial")
                    numarConflicte = jurnal.conflicte.count
                    salveazaJurnal()
                    stare = .conflict
                    return false
                }

                let personajAplicat = MaparePersonajSincronizare.pastreazaEchipamenteLocaleNedetinute(
                    din: personajLocal,
                    peste: personajCloud,
                    coduriDetinute: cloud.coduriDetinute,
                    sloturiCatalog: cloud.sloturiCatalog
                )
                aplicaPersonaj(personajAplicat)
                jurnal.personajConfirmat = personajCloud
            } else {
                jurnal.personajConfirmat = Personaj()
            }
            salveazaJurnal()
        }

        let confirmat = jurnal.personajConfirmat ?? Personaj()
        let personajCloud = cloud.personaj ?? Personaj()
        let rezultat = MaparePersonajSincronizare.imbina(
            local: StocarePersonaj.incarca(din: profil.defaults),
            confirmat: confirmat,
            cloud: personajCloud,
            coduriDetinute: cloud.coduriDetinute,
            sloturiCatalog: cloud.sloturiCatalog
        )
        jurnal.echipamenteIncompatibile = rezultat.echipamenteIncompatibile

        if rezultat.personaj != StocarePersonaj.incarca(din: profil.defaults) {
            aplicaPersonaj(rezultat.personaj)
        }

        if !rezultat.conflicte.isEmpty {
            jurnal.personajConfirmat = personajCloud
            jurnal.conflicte.formUnion(rezultat.conflicte)
            numarConflicte = jurnal.conflicte.count
            salveazaJurnal()
            stare = .conflict
            return false
        }

        let creeazaPersonajRemote = cloud.personaj == nil
            && (!rezultat.campuriDeTrimis.isEmpty || !rezultat.sloturiDeTrimis.isEmpty)
        var operatii = [OperatieSincronizare]()
        if creeazaPersonajRemote {
            let payload = PatchPersonajSincronizare(
                personaj: rezultat.personaj,
                campuri: Set(CampPersonajSincronizabil.allCases)
            )
            operatii.append(OperatieSincronizare(
                tip: "character",
                cheie: utilizatorID.uuidString.lowercased(),
                revizieDeBaza: 0,
                date: .personaj(payload)
            ))
        } else if !rezultat.campuriDeTrimis.isEmpty {
            let cheie = utilizatorID.uuidString.lowercased()
            let cheieReviziePersonaj = cheieRevizie(tip: "character", cheie: cheie)
            operatii.append(OperatieSincronizare(
                tip: "character",
                cheie: cheie,
                revizieDeBaza: cloud.reviziile[cheieReviziePersonaj] ?? 0,
                date: .personaj(PatchPersonajSincronizare(
                    personaj: rezultat.personaj,
                    campuri: rezultat.campuriDeTrimis
                ))
            ))
        }

        for slot in rezultat.sloturiDeTrimis.sorted(by: { $0.rawValue < $1.rawValue }) {
            let identificator = rezultat.personaj.echipament.obiect(in: slot)?.identificatorObiect
            let cheieRevizieEchipament = cheieRevizie(tip: "equipment", cheie: slot.rawValue)
            operatii.append(OperatieSincronizare(
                tip: "equipment",
                cheie: slot.rawValue,
                revizieDeBaza: cloud.reviziile[cheieRevizieEchipament] ?? 0,
                date: .echipament(PatchEchipamentSincronizare(
                    identificatorObiect: identificator,
                    esteEchipat: identificator != nil
                ))
            ))
        }

        guard !operatii.isEmpty else {
            jurnal.personajConfirmat = rezultat.baza
            salveazaJurnal()
            return true
        }

        jurnal.loturi.append(contentsOf: imparteInLoturi(
            operatii,
            functieRPC: "apply_profile_sync_batch"
        ))
        salveazaJurnal()
        guard await trimiteLoturileSalvate() else { return false }

        var bazaConfirmata = rezultat.baza
        if creeazaPersonajRemote {
            for camp in CampPersonajSincronizabil.allCases {
                MaparePersonajSincronizare.copiaza(camp, din: rezultat.personaj, in: &bazaConfirmata)
            }
        }
        jurnal.personajConfirmat = bazaConfirmata
        salveazaJurnal()
        return true
    }

    private func personajPentruPastrareaDatelorIndependente(
        local: Personaj,
        cloud: Personaj
    ) -> Personaj {
        if jurnal.conflicte.contains("character:initial") { return cloud }

        var rezultat = local
        for camp in CampPersonajSincronizabil.allCases
        where jurnal.conflicte.contains("character:\(camp.rawValue)") {
            MaparePersonajSincronizare.copiaza(camp, din: cloud, in: &rezultat)
        }
        for slot in SlotEchipament.allCases
        where jurnal.conflicte.contains("equipment:\(slot.rawValue)") {
            MaparePersonajSincronizare.copiazaEchipament(din: cloud, slot: slot, in: &rezultat)
        }
        return rezultat
    }

    private func aplicaPersonaj(_ personaj: Personaj) {
        personajAplicatDinCloud = personaj
        StocarePersonaj.salveaza(personaj, in: profil.defaults)
        aplicaPersonajDinCloud?(personaj)
    }

    private func aplicaPreferinteRemote(_ cloud: PreferinteProfil, suprascrie: Bool = false) async {
        let locale = PreferinteProfil(defaults: profil.defaults)
        var rezultat = locale
        for camp in CampPreferintaProfil.allCases
        where suprascrie || !jurnal.campuriPreferinteInAsteptare.contains(camp) {
            rezultat.copiaza(camp, din: cloud)
        }

        let mementoSASchimbat = locale.mementoActiv != rezultat.mementoActiv
            || locale.mementoMinute != rezultat.mementoMinute
        aplicaPreferinteDinCloud = true
        defer { aplicaPreferinteDinCloud = false }
        preferinteObservate = rezultat
        rezultat.salveaza(in: profil.defaults)
        preferinteObservate = PreferinteProfil(defaults: profil.defaults)

        for camp in jurnal.campuriPreferinteInAsteptare
        where rezultat.valoare(pentru: camp) == cloud.valoare(pentru: camp) {
            jurnal.campuriPreferinteInAsteptare.remove(camp)
        }
        salveazaJurnal()

        if mementoSASchimbat {
            await MementoZilnic.sincronizeazaConfiguratiaCloud(defaults: profil.defaults)
        }
    }

    private func confirmaPreferintaSincronizata(_ operatie: OperatieSincronizare) {
        let preferinteLocale = PreferinteProfil(defaults: profil.defaults)
        switch operatie.date {
        case let .profil(payload):
            if preferinteLocale.numeProfil == payload.numeAfisat {
                jurnal.campuriPreferinteInAsteptare.remove(.numeProfil)
            }
        case let .preferinte(payload):
            let valori: [(CampPreferintaProfil, ValoarePreferintaProfil?)] = [
                (.tema, payload.tema.map(ValoarePreferintaProfil.text)),
                (.modAspect, payload.modAspect.map(ValoarePreferintaProfil.text)),
                (.accent, payload.accent.map(ValoarePreferintaProfil.text)),
                (.sunete, payload.sunete.map(ValoarePreferintaProfil.flag)),
                (.haptice, payload.haptice.map(ValoarePreferintaProfil.flag)),
                (.animatii, payload.animatii.map(ValoarePreferintaProfil.flag)),
                (.mementoActiv, payload.mementoActiv.map(ValoarePreferintaProfil.flag)),
                (.mementoMinute, payload.mementoMinute.map(ValoarePreferintaProfil.numar))
            ]
            for (camp, valoare) in valori where valoare == preferinteLocale.valoare(pentru: camp) {
                jurnal.campuriPreferinteInAsteptare.remove(camp)
            }
        default:
            break
        }
        preferinteObservate = preferinteLocale
    }

    private func ascultaPreferinteleLocale() {
        guard observatorPreferinte == nil else { return }
        observatorPreferinte = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: profil.defaults,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.observaSchimbareaPreferintelorLocale()
            }
        }
    }

    private func observaSchimbareaPreferintelorLocale() {
        let noi = PreferinteProfil(defaults: profil.defaults)
        if aplicaPreferinteDinCloud {
            preferinteObservate = noi
            return
        }
        guard let anterioare = preferinteObservate else {
            preferinteObservate = noi
            return
        }

        for camp in CampPreferintaProfil.allCases
        where anterioare.valoare(pentru: camp) != noi.valoare(pentru: camp) {
            jurnal.campuriPreferinteInAsteptare.insert(camp)
        }
        preferinteObservate = noi
        guard !jurnal.campuriPreferinteInAsteptare.isEmpty else { return }
        salveazaJurnal()
        programeazaSincronizarea()
    }

    private func actualizeazaReviziile(cu noi: [String: Int64]) {
        for (cheie, revizie) in noi {
            jurnal.reviziile[cheie] = max(jurnal.reviziile[cheie] ?? 0, revizie)
        }
    }

    private func incarcaPagini<T: Decodable>(_ tabel: String) async throws -> [T] {
        var rezultat: [T] = []
        var inceput = 0
        let dimensiunePagina = 500
        while true {
            try Task.checkCancellation()
            guard sesiuneaEsteValida else { throw CancellationError() }
            let pagina: [T] = try await client.from(tabel)
                .select()
                .eq("user_id", value: utilizatorID.uuidString)
                .range(from: inceput, to: inceput + dimensiunePagina - 1)
                .execute()
                .value
            rezultat.append(contentsOf: pagina)
            try Task.checkCancellation()
            guard pagina.count == dimensiunePagina else { break }
            inceput += dimensiunePagina
        }
        return rezultat
    }

    private func incarcaCatalogCosmetic() async throws -> [RandCatalogCosmeticRemote] {
        try Task.checkCancellation()
        guard sesiuneaEsteValida else { throw CancellationError() }
        return try await client.from("cosmetic_catalog")
            .select("item_code,slot")
            .eq("is_available", value: true)
            .execute()
            .value
    }

    private func pornesteRealtime() async {
        guard sesiuneaEsteValida, canal == nil else { return }
        let canalNou = client.channel("habit-sync-\(utilizatorID.uuidString)")
        let tabele = ["profiles", "profile_preferences", "habits", "habit_completions", "daily_snapshots", "daily_snapshot_entries", "village_buildings", "characters", "character_equipment", "cosmetic_inventory"]
        let fluxuri = tabele.map { tabel in
            canalNou.postgresChange(
                AnyAction.self,
                schema: "public",
                table: tabel,
                filter: .eq("user_id", value: utilizatorID.uuidString)
            )
        }
        canal = canalNou
        sarciniRealtime = fluxuri.map { flux in
            Task { [weak self] in
                for await _ in flux {
                    guard let self, !Task.isCancelled else { return }
                    self.programeazaSincronizarea()
                }
            }
        }
        do {
            try await canalNou.subscribeWithError()
            guard aplicatiaEsteActiva, sesiuneaEsteValida else {
                sarciniRealtime.forEach { $0.cancel() }
                sarciniRealtime.removeAll()
                canal = nil
                Task { await client.removeChannel(canalNou) }
                return
            }
            realtimeTrebuieRepornit = false
        } catch {
            guard !Task.isCancelled else { return }
            sarciniRealtime.forEach { $0.cancel() }
            sarciniRealtime.removeAll()
            canal = nil
            realtimeTrebuieRepornit = true
            Task { await client.removeChannel(canalNou) }
            seteazaEroare(error)
        }
    }

    private func aplica(_ stareNoua: StareObiceiuri) {
        var cuEvenimenteLocale = stareNoua
        let evenimenteLocale = Dictionary(
            uniqueKeysWithValues: gestionar.stare.instantaneeZilnice.map { ($0.id, $0.evenimenteRPG) }
        )
        cuEvenimenteLocale.instantaneeZilnice = cuEvenimenteLocale.instantaneeZilnice.map { instantaneu in
            var instantaneu = instantaneu
            instantaneu.evenimenteRPG = evenimenteLocale[instantaneu.id] ?? []
            return instantaneu
        }
        do {
            try gestionar.importaCopia(cuEvenimenteLocale)
            stareAplicataDinCloud = gestionar.stare
        } catch {
            seteazaEroare(error)
        }
    }

    private func seteazaEroare(_ eroare: Error) {
        if let urlEroare = eroare as? URLError,
           [.notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .timedOut, .dataNotAllowed].contains(urlEroare.code) {
            stare = .offline
            programeazaRetry()
        } else {
            stare = .eroare
        }
    }

    private func programeazaRetry() {
        guard aplicatiaEsteActiva, retryTask == nil else { return }
        let secunde = min(60.0, pow(2.0, Double(min(numarIncercari, 5))))
        numarIncercari += 1
        let identificator = UUID()
        retryID = identificator
        retryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(secunde * 1_000_000_000))
            guard let self,
                  !Task.isCancelled,
                  self.retryID == identificator,
                  self.aplicatiaEsteActiva else { return }
            self.retryTask = nil
            if self.canal == nil {
                await self.pornesteRealtime()
            }
            await self.sincronizeazaAcumSiAsteapta()
        }
    }

    private func marcheazaConexiuneaReusita() {
        guard !realtimeTrebuieRepornit else { return }
        numarIncercari = 0
        anuleazaRetry()
    }

    private func anuleazaRetry() {
        retryID = UUID()
        retryTask?.cancel()
        retryTask = nil
    }

    private func actualizeazaStareaDinJurnal() {
        numarConflicte = jurnal.conflicte.count
        if !jurnal.conflicte.isEmpty { stare = .conflict }
        else if jurnal.importLocalNecesara { stare = .importLocalNecesara }
        else if !jurnal.loturi.isEmpty || !jurnal.campuriPreferinteInAsteptare.isEmpty { stare = .inAsteptare }
        else if let data = jurnal.ultimaSincronizare { stare = .sincronizata(data) }
    }

    private var sesiuneaEsteValida: Bool {
        client.auth.currentUser?.id == utilizatorID
    }

    private func salveazaJurnal() {
        jurnal.salveaza(in: profil.defaults)
    }

    private func creeazaBackupLocal() throws {
        let sursa = profil.fisierObiceiuri
        guard FileManager.default.fileExists(atPath: sursa.path) else { return }
        let backupuri = sursa.deletingLastPathComponent().appendingPathComponent("Backups", isDirectory: true)
        try FileManager.default.createDirectory(at: backupuri, withIntermediateDirectories: true)
        let destinatie = backupuri.appendingPathComponent("obiceiuri-inaintea-importului-cloud.json")
        guard !FileManager.default.fileExists(atPath: destinatie.path) else { return }
        try FileManager.default.copyItem(at: sursa, to: destinatie)
        _ = try StocareObiceiuriJSON.pregatesteImportul(Data(contentsOf: destinatie))
    }
}

private enum CheiCacheCosmetice {
    static let inventar = "habitquest.cosmetics.inventory.v1"
    static let catalog = "habitquest.cosmetics.catalog.v1"
}

private enum CampPreferintaProfil: String, CaseIterable {
    case numeProfil = "numeProfilLocal"
    case tema = "temaCromatica"
    case modAspect = "temaAplicatie"
    case accent = "accentCromatic"
    case sunete = "efecteSonoreActive"
    case haptice = "vibratiiActive"
    case animatii = "animatiiActive"
    case mementoActiv = "mementoZilnicActiv"
    case mementoMinute = "mementoZilnicMinute"
}

private enum ValoarePreferintaProfil: Equatable {
    case text(String)
    case flag(Bool)
    case numar(Int)
}

private struct PreferinteProfil: Equatable {
    var numeProfil: String
    var tema: TemaCromatica
    var modAspect: ModAspect
    var accent: AccentCromatic
    var sunete: Bool
    var haptice: Bool
    var animatii: Bool
    var mementoActiv: Bool
    var mementoMinute: Int

    init(defaults: UserDefaults) {
        numeProfil = defaults.string(forKey: "numeProfilLocal") ?? ""
        tema = defaults.string(forKey: TemaCromatica.cheie).flatMap(TemaCromatica.init(rawValue:)) ?? .cloud
        modAspect = defaults.string(forKey: ModAspect.cheie).flatMap(ModAspect.init(rawValue:)) ?? .sistem
        accent = defaults.string(forKey: AccentCromatic.cheie).flatMap(AccentCromatic.init(rawValue:)) ?? .automat
        sunete = defaults.object(forKey: "efecteSonoreActive") as? Bool ?? true
        haptice = defaults.object(forKey: "vibratiiActive") as? Bool ?? true
        animatii = defaults.object(forKey: "animatiiActive") as? Bool ?? true
        mementoActiv = defaults.object(forKey: "mementoZilnicActiv") as? Bool ?? false
        let minute = defaults.object(forKey: "mementoZilnicMinute") as? Int ?? 20 * 60
        mementoMinute = min(max(minute, 0), 23 * 60 + 59)
    }

    init(nume: String, preferinte: RandPreferinteRemote?) throws {
        numeProfil = nume
        guard let tema = TemaCromatica(rawValue: preferinte?.tema ?? "cloud"),
              let modAspect = Self.modAspectDinCloud(preferinte?.modAspect ?? "system"),
              let accent = AccentCromatic(rawValue: preferinte?.accent ?? "automat")
        else { throw EroareConversieSincronizare.dateInvalide }
        self.tema = tema
        self.modAspect = modAspect
        self.accent = accent
        sunete = preferinte?.sunete ?? true
        haptice = preferinte?.haptice ?? true
        animatii = preferinte?.animatii ?? true
        mementoActiv = preferinte?.mementoActiv ?? false
        let minute = preferinte?.mementoMinute ?? 20 * 60
        guard (0...23 * 60 + 59).contains(minute) else {
            throw EroareConversieSincronizare.dateInvalide
        }
        mementoMinute = minute
    }

    func valoare(pentru camp: CampPreferintaProfil) -> ValoarePreferintaProfil {
        switch camp {
        case .numeProfil: .text(numeProfil)
        case .tema: .text(tema.rawValue)
        case .modAspect: .text(modAspect.rawValue)
        case .accent: .text(accent.rawValue)
        case .sunete: .flag(sunete)
        case .haptice: .flag(haptice)
        case .animatii: .flag(animatii)
        case .mementoActiv: .flag(mementoActiv)
        case .mementoMinute: .numar(mementoMinute)
        }
    }

    mutating func copiaza(_ camp: CampPreferintaProfil, din sursa: PreferinteProfil) {
        switch camp {
        case .numeProfil: numeProfil = sursa.numeProfil
        case .tema: tema = sursa.tema
        case .modAspect: modAspect = sursa.modAspect
        case .accent: accent = sursa.accent
        case .sunete: sunete = sursa.sunete
        case .haptice: haptice = sursa.haptice
        case .animatii: animatii = sursa.animatii
        case .mementoActiv: mementoActiv = sursa.mementoActiv
        case .mementoMinute: mementoMinute = sursa.mementoMinute
        }
    }

    func salveaza(in defaults: UserDefaults) {
        defaults.set(numeProfil, forKey: CampPreferintaProfil.numeProfil.rawValue)
        defaults.set(tema.rawValue, forKey: CampPreferintaProfil.tema.rawValue)
        defaults.set(modAspect.rawValue, forKey: CampPreferintaProfil.modAspect.rawValue)
        defaults.set(accent.rawValue, forKey: CampPreferintaProfil.accent.rawValue)
        defaults.set(sunete, forKey: CampPreferintaProfil.sunete.rawValue)
        defaults.set(haptice, forKey: CampPreferintaProfil.haptice.rawValue)
        defaults.set(animatii, forKey: CampPreferintaProfil.animatii.rawValue)
        defaults.set(mementoActiv, forKey: CampPreferintaProfil.mementoActiv.rawValue)
        defaults.set(mementoMinute, forKey: CampPreferintaProfil.mementoMinute.rawValue)
    }

    func patch(pentru campuri: Set<CampPreferintaProfil>) -> PreferinteSyncPatch {
        PreferinteSyncPatch(
            tema: campuri.contains(.tema) ? tema.rawValue : nil,
            modAspect: campuri.contains(.modAspect) ? Self.modAspectPentruCloud(modAspect) : nil,
            accent: campuri.contains(.accent) ? accent.rawValue : nil,
            sunete: campuri.contains(.sunete) ? sunete : nil,
            haptice: campuri.contains(.haptice) ? haptice : nil,
            animatii: campuri.contains(.animatii) ? animatii : nil,
            mementoActiv: campuri.contains(.mementoActiv) ? mementoActiv : nil,
            mementoMinute: campuri.contains(.mementoMinute) ? mementoMinute : nil
        )
    }

    private static func modAspectDinCloud(_ valoare: String) -> ModAspect? {
        switch valoare {
        case "system": .sistem
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private static func modAspectPentruCloud(_ valoare: ModAspect) -> String {
        switch valoare {
        case .sistem: "system"
        case .light: "light"
        case .dark: "dark"
        }
    }
}

struct JurnalSincronizare: Codable {
    var stareConfirmata: StareObiceiuri?
    var personajConfirmat: Personaj?
    var reviziile: [String: Int64] = [:]
    var loturi: [LotSincronizare] = []
    var conflicte: Set<String> = []
    var echipamenteIncompatibile: Set<String> = []
    var importLocalNecesara = false
    var ultimaSincronizare: Date?
    private var campuriPreferinteAsteptare: Set<String>?

    private enum CodingKeys: String, CodingKey {
        case stareConfirmata
        case personajConfirmat
        case reviziile
        case loturi
        case conflicte
        case echipamenteIncompatibile
        case importLocalNecesara
        case ultimaSincronizare
        case campuriPreferinteAsteptare
    }

    fileprivate var campuriPreferinteInAsteptare: Set<CampPreferintaProfil> {
        get { Set((campuriPreferinteAsteptare ?? []).compactMap(CampPreferintaProfil.init(rawValue:))) }
        set { campuriPreferinteAsteptare = Set(newValue.map(\.rawValue)) }
    }

    private static let cheie = "habitquest.sync.journal.v1"

    init() {
        stareConfirmata = nil
        personajConfirmat = nil
        reviziile = [:]
        loturi = []
        conflicte = []
        echipamenteIncompatibile = []
        importLocalNecesara = false
        ultimaSincronizare = nil
        campuriPreferinteAsteptare = nil
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        stareConfirmata = try container.decodeIfPresent(StareObiceiuri.self, forKey: .stareConfirmata)
        personajConfirmat = try container.decodeIfPresent(Personaj.self, forKey: .personajConfirmat)
        reviziile = try container.decodeIfPresent([String: Int64].self, forKey: .reviziile) ?? [:]
        loturi = try container.decodeIfPresent([LotSincronizare].self, forKey: .loturi) ?? []
        conflicte = try container.decodeIfPresent(Set<String>.self, forKey: .conflicte) ?? []
        echipamenteIncompatibile = try container.decodeIfPresent(Set<String>.self, forKey: .echipamenteIncompatibile) ?? []
        importLocalNecesara = try container.decodeIfPresent(Bool.self, forKey: .importLocalNecesara) ?? false
        ultimaSincronizare = try container.decodeIfPresent(Date.self, forKey: .ultimaSincronizare)
        campuriPreferinteAsteptare = try container.decodeIfPresent(Set<String>.self, forKey: .campuriPreferinteAsteptare)
    }

    static func incarca(din defaults: UserDefaults) -> Self {
        guard let date = defaults.data(forKey: cheie),
              let jurnal = try? JSONDecoder().decode(Self.self, from: date) else { return Self() }
        return jurnal
    }

    func salveaza(in defaults: UserDefaults) {
        guard let date = try? JSONEncoder().encode(self) else { return }
        defaults.set(date, forKey: Self.cheie)
    }
}

struct LotSincronizare: Codable {
    let pOperationID: UUID
    let pOperations: [OperatieSincronizare]
    private var functieSalvata: String?

    var functieRPC: String { functieSalvata ?? "apply_habit_sync_batch" }

    enum CodingKeys: String, CodingKey {
        case pOperationID = "p_operation_id"
        case pOperations = "p_operations"
        case functieSalvata = "sync_function"
    }

    init(pOperationID: UUID, pOperations: [OperatieSincronizare], functieRPC: String = "apply_habit_sync_batch") {
        self.pOperationID = pOperationID
        self.pOperations = pOperations
        functieSalvata = functieRPC == "apply_habit_sync_batch" ? nil : functieRPC
    }
}

private struct ParametriLotSincronizare: Encodable {
    let pOperationID: UUID
    let pOperations: [OperatieSincronizare]

    enum CodingKeys: String, CodingKey {
        case pOperationID = "p_operation_id"
        case pOperations = "p_operations"
    }

    init(_ lot: LotSincronizare) {
        pOperationID = lot.pOperationID
        pOperations = lot.pOperations
    }
}

struct OperatieSincronizare: Codable {
    let tip: String
    let cheie: String
    let revizieDeBaza: Int64
    let date: PayloadSincronizare

    enum CodingKeys: String, CodingKey {
        case tip = "type"
        case cheie = "key"
        case revizieDeBaza = "base_revision"
        case date = "data"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tip, forKey: .tip)
        try container.encode(cheie, forKey: .cheie)
        try container.encode(revizieDeBaza, forKey: .revizieDeBaza)
        try container.encode(date, forKey: .date)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tip = try container.decode(String.self, forKey: .tip)
        cheie = try container.decode(String.self, forKey: .cheie)
        revizieDeBaza = try container.decode(Int64.self, forKey: .revizieDeBaza)
        let dataContainer = try container.superDecoder(forKey: .date)
        switch tip {
        case "habit": date = .obicei(try ObiceiSyncPayload(from: dataContainer))
        case "completion": date = .completare(try CompletareSyncPayload(from: dataContainer))
        case "snapshot": date = .instantaneu(try InstantaneuSyncPayload(from: dataContainer))
        case "building": date = .cladire(try CladireSyncPayload(from: dataContainer))
        case "profile": date = .profil(try ProfilSyncPayload(from: dataContainer))
        case "preferences": date = .preferinte(try PreferinteSyncPatch(from: dataContainer))
        case "character": date = .personaj(try PatchPersonajSincronizare(from: dataContainer))
        case "equipment": date = .echipament(try PatchEchipamentSincronizare(from: dataContainer))
        default: throw DecodingError.dataCorruptedError(forKey: .tip, in: container, debugDescription: "Tip de operație necunoscut.")
        }
    }

    init(tip: String, cheie: String, revizieDeBaza: Int64, date: PayloadSincronizare) {
        self.tip = tip
        self.cheie = cheie
        self.revizieDeBaza = revizieDeBaza
        self.date = date
    }
}

enum PayloadSincronizare: Encodable {
    case obicei(ObiceiSyncPayload)
    case completare(CompletareSyncPayload)
    case instantaneu(InstantaneuSyncPayload)
    case cladire(CladireSyncPayload)
    case profil(ProfilSyncPayload)
    case preferinte(PreferinteSyncPatch)
    case personaj(PatchPersonajSincronizare)
    case echipament(PatchEchipamentSincronizare)

    func encode(to encoder: Encoder) throws {
        switch self {
        case let .obicei(valoare): try valoare.encode(to: encoder)
        case let .completare(valoare): try valoare.encode(to: encoder)
        case let .instantaneu(valoare): try valoare.encode(to: encoder)
        case let .cladire(valoare): try valoare.encode(to: encoder)
        case let .profil(valoare): try valoare.encode(to: encoder)
        case let .preferinte(valoare): try valoare.encode(to: encoder)
        case let .personaj(valoare): try valoare.encode(to: encoder)
        case let .echipament(valoare): try valoare.encode(to: encoder)
        }
    }
}

struct ObiceiSyncPayload: Codable {
    let id: UUID
    let nume: String
    let tip: String
    let dificultate: String?
    let categorie: String?
    let obiectiv: Int
    let unitate: String
    let frecventa: String
    let tintaSaptamanala: Int?
    let dataCrearii: String
    let arhivat: Bool
    let sters: Bool

    enum CodingKeys: String, CodingKey {
        case id, nume = "name", tip = "habit_type", dificultate = "difficulty"
        case categorie = "category", obiectiv = "goal_value", unitate = "goal_unit"
        case frecventa = "frequency_type", tintaSaptamanala = "weekly_target"
        case dataCrearii = "created_at", arhivat = "archived", sters = "deleted"
    }
}

struct CompletareSyncPayload: Codable {
    let obiceiID: UUID
    let zi: String
    let rezultat: String
    let dataCompletarii: String
    let stearsa: Bool

    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", zi = "completed_on", rezultat = "outcome"
        case dataCompletarii = "completed_at", stearsa = "deleted"
    }
}

struct IntrareSyncPayload: Codable {
    let obiceiID: UUID
    let nume: String?
    let tip: String?
    let obiectiv: Int?
    let unitate: String?
    let frecventa: String?
    let tintaSaptamanala: Int?
    let rezultat: String
    let rezultatSaptamanal: String?

    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", nume = "habit_name", tip = "habit_type"
        case obiectiv = "goal_value", unitate = "goal_unit", frecventa = "frequency_type"
        case tintaSaptamanala = "weekly_target", rezultat = "daily_result", rezultatSaptamanal = "weekly_result"
    }
}

struct InstantaneuSyncPayload: Codable {
    let zi: String
    let esteFinalizat: Bool
    let intrari: [IntrareSyncPayload]
    let sters: Bool

    enum CodingKeys: String, CodingKey {
        case zi = "snapshot_date", esteFinalizat = "is_finalized", intrari = "entries", sters = "deleted"
    }
}

struct CladireSyncPayload: Codable {
    let obiceiID: UUID
    let tip: String
    let x: Double
    let y: Double

    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", tip = "building_type", x = "position_x", y = "position_y"
    }
}

struct ProfilSyncPayload: Codable {
    let numeAfisat: String
    enum CodingKeys: String, CodingKey { case numeAfisat = "display_name" }
}

struct PreferinteSyncPatch: Codable {
    let tema: String?
    let modAspect: String?
    let accent: String?
    let sunete: Bool?
    let haptice: Bool?
    let animatii: Bool?
    let mementoActiv: Bool?
    let mementoMinute: Int?

    enum CodingKeys: String, CodingKey {
        case tema = "theme", modAspect = "appearance_mode", accent
        case sunete = "sounds_enabled", haptice = "haptics_enabled"
        case animatii = "animations_enabled", mementoActiv = "daily_reminder_enabled"
        case mementoMinute = "daily_reminder_minute"
    }
}

private struct RezultatLotSincronizare: Decodable {
    let aplicate: [OperatieAplicata]
    let conflicte: [OperatieConflict]

    enum CodingKeys: String, CodingKey {
        case aplicate = "applied", conflicte
    }
}

private struct OperatieAplicata: Decodable {
    let tip: String
    let cheie: String
    let revizie: Int64
    enum CodingKeys: String, CodingKey { case tip = "type", cheie = "key", revizie = "revision" }
}

private struct OperatieConflict: Decodable {
    let tip: String
    let cheie: String
    enum CodingKeys: String, CodingKey { case tip = "type", cheie = "key" }
}

private struct RandObiceiRemote: Decodable {
    let id: UUID
    let nume: String
    let tip: String
    let dificultate: String?
    let categorie: String?
    let obiectiv: Int
    let unitate: String
    let frecventa: String
    let tintaSaptamanala: Int?
    let dataCrearii: String
    let arhivatLa: String?
    let stersLa: String?
    let revizie: Int64
    enum CodingKeys: String, CodingKey {
        case id, nume = "name", tip = "habit_type", dificultate = "difficulty", categorie = "category"
        case obiectiv = "goal_value", unitate = "goal_unit", frecventa = "frequency_type"
        case tintaSaptamanala = "weekly_target", dataCrearii = "created_at"
        case arhivatLa = "archived_at", stersLa = "deleted_at", revizie = "revision"
    }
}

private struct RandCompletareRemote: Decodable {
    let obiceiID: UUID
    let zi: String
    let rezultat: String
    let stearsaLa: String?
    let revizie: Int64
    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", zi = "completed_on", rezultat = "outcome"
        case stearsaLa = "deleted_at", revizie = "revision"
    }
}

private struct RandInstantaneuRemote: Decodable {
    let id: UUID
    let zi: String
    let esteFinalizat: Bool
    let stersLa: String?
    let revizie: Int64
    enum CodingKeys: String, CodingKey {
        case id, zi = "snapshot_date", esteFinalizat = "is_finalized", stersLa = "deleted_at", revizie = "revision"
    }
}

private struct RandIntrareInstantaneuRemote: Decodable {
    let idInstantaneu: UUID
    let obiceiID: UUID
    let nume: String?
    let tip: String?
    let obiectiv: Int?
    let unitate: String?
    let frecventa: String?
    let tintaSaptamanala: Int?
    let rezultat: String
    let rezultatSaptamanal: String?
    enum CodingKeys: String, CodingKey {
        case idInstantaneu = "snapshot_id", obiceiID = "habit_id", nume = "habit_name"
        case tip = "habit_type", obiectiv = "goal_value", unitate = "goal_unit"
        case frecventa = "frequency_type", tintaSaptamanala = "weekly_target"
        case rezultat = "daily_result", rezultatSaptamanal = "weekly_result"
    }
}

private struct RandCladireRemote: Decodable {
    let obiceiID: UUID
    let tip: String
    let x: Double
    let y: Double
    let revizie: Int64
    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", tip = "building_type", x = "position_x", y = "position_y", revizie = "revision"
    }
}

private struct RandProfilRemote: Decodable {
    let numeAfisat: String?
    let revizie: Int64
    enum CodingKeys: String, CodingKey { case numeAfisat = "display_name", revizie = "revision" }
}

private struct RandPreferinteRemote: Decodable {
    let tema: String
    let modAspect: String
    let accent: String
    let sunete: Bool
    let haptice: Bool
    let animatii: Bool
    let mementoActiv: Bool
    let mementoMinute: Int
    let revizie: Int64

    enum CodingKeys: String, CodingKey {
        case tema = "theme", modAspect = "appearance_mode", accent
        case sunete = "sounds_enabled", haptice = "haptics_enabled"
        case animatii = "animations_enabled", mementoActiv = "daily_reminder_enabled"
        case mementoMinute = "daily_reminder_minute", revizie = "revision"
    }
}

private struct RandPersonajRemote: Decodable {
    let nume: String?
    let clasa: String?
    let gen: String?
    let appearance: AspectPersonajSincronizare?
    let palette: PaletaPersonaj?
    let revizie: Int64

    enum CodingKeys: String, CodingKey {
        case nume = "display_name"
        case clasa = "character_class"
        case gen = "gender"
        case appearance
        case palette
        case revizie = "revision"
    }
}

private struct RandEchipamentRemote: Decodable {
    let slot: String
    let identificatorObiect: String?
    let stersLa: String?
    let revizie: Int64

    enum CodingKeys: String, CodingKey {
        case slot
        case identificatorObiect = "item_code"
        case stersLa = "deleted_at"
        case revizie = "revision"
    }
}

private struct RandInventarCosmeticRemote: Decodable {
    let identificatorObiect: String
    enum CodingKeys: String, CodingKey { case identificatorObiect = "item_code" }
}

private struct RandCatalogCosmeticRemote: Decodable {
    let identificatorObiect: String
    let slot: String
    enum CodingKeys: String, CodingKey {
        case identificatorObiect = "item_code"
        case slot
    }
}

private struct DateCloud {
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

private struct RezultatImbinare {
    let stare: StareObiceiuri
    let conflicte: Set<String>
}

private enum EroareConversieSincronizare: Error { case dateInvalide }

private func parseazaEnum<T>(_ valoare: String?, transformare: (String) -> T?) throws -> T? {
    guard let valoare else { return nil }
    guard let rezultat = transformare(valoare) else {
        throw EroareConversieSincronizare.dateInvalide
    }
    return rezultat
}

private func parseazaFrecventa(_ frecventa: String?, tinta: Int?) throws -> FrecventaObicei? {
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

private func cheieRevizie(tip: String, cheie: String) -> String { "\(tip):\(cheie)" }

private func dateaza(_ zi: ZiCalendaristica) -> String {
    String(format: "%04d-%02d-%02d", zi.an, zi.luna, zi.zi)
}

private func parseazaZi(_ valoare: String) throws -> ZiCalendaristica {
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

private func parseazaData(_ valoare: String) -> Date? {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.date(from: valoare) ?? {
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: valoare)
    }()
}

private func serializeazaData(_ valoare: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.string(from: valoare)
}

private func normalizeaza(_ stare: StareObiceiuri) -> StareObiceiuri {
    var stare = stare
    stare.instantaneeZilnice = stare.instantaneeZilnice.map { instantaneu in
        var instantaneu = instantaneu
        instantaneu.evenimenteRPG = []
        return instantaneu
    }
    return stare
}

private func esteGoala(_ stare: StareObiceiuri) -> Bool {
    stare.obiceiuri.isEmpty && stare.completari.isEmpty && stare.instantaneeZilnice.isEmpty && stare.pozitiiCladiri.isEmpty
}

private func imbina<T: Equatable>(
    baza: [String: T], local: [String: T], cloud: [String: T],
    tip: String, conflicte: inout Set<String>
) -> [String: T] {
    let chei = Set(baza.keys).union(local.keys).union(cloud.keys)
    var rezultat: [String: T] = [:]
    for cheie in chei {
        let valoareBaza = baza[cheie]
        let valoareLocala = local[cheie]
        let valoareCloud = cloud[cheie]
        let localSchimbat = valoareLocala != valoareBaza
        let cloudSchimbat = valoareCloud != valoareBaza
        if localSchimbat && cloudSchimbat && valoareLocala != valoareCloud {
            conflicte.insert(cheieRevizie(tip: tip, cheie: cheie))
            if let valoareLocala { rezultat[cheie] = valoareLocala }
        } else if localSchimbat {
            if let valoareLocala { rezultat[cheie] = valoareLocala }
        } else if let valoareCloud {
            rezultat[cheie] = valoareCloud
        }
    }
    return rezultat
}

private func imbina(local: StareObiceiuri, confirmata: StareObiceiuri, cloud: StareObiceiuri) -> RezultatImbinare {
    let baza = normalizeaza(confirmata)
    let local = normalizeaza(local)
    let cloud = normalizeaza(cloud)
    var conflicte = Set<String>()
    let obiceiuri = imbina(
        baza: Dictionary(uniqueKeysWithValues: baza.obiceiuri.map { ($0.id.uuidString, $0) }),
        local: Dictionary(uniqueKeysWithValues: local.obiceiuri.map { ($0.id.uuidString, $0) }),
        cloud: Dictionary(uniqueKeysWithValues: cloud.obiceiuri.map { ($0.id.uuidString, $0) }),
        tip: "habit", conflicte: &conflicte
    )
    let completari = imbina(
        baza: Dictionary(uniqueKeysWithValues: baza.completari.map { ($0.id, $0) }),
        local: Dictionary(uniqueKeysWithValues: local.completari.map { ($0.id, $0) }),
        cloud: Dictionary(uniqueKeysWithValues: cloud.completari.map { ($0.id, $0) }),
        tip: "completion", conflicte: &conflicte
    )
    let instantanee = imbina(
        baza: Dictionary(uniqueKeysWithValues: baza.instantaneeZilnice.map { ($0.id, $0) }),
        local: Dictionary(uniqueKeysWithValues: local.instantaneeZilnice.map { ($0.id, $0) }),
        cloud: Dictionary(uniqueKeysWithValues: cloud.instantaneeZilnice.map { ($0.id, $0) }),
        tip: "snapshot", conflicte: &conflicte
    )
    let cladiri = imbina(
        baza: Dictionary(uniqueKeysWithValues: baza.pozitiiCladiri.map { ($0.obiceiID.uuidString, $0) }),
        local: Dictionary(uniqueKeysWithValues: local.pozitiiCladiri.map { ($0.obiceiID.uuidString, $0) }),
        cloud: Dictionary(uniqueKeysWithValues: cloud.pozitiiCladiri.map { ($0.obiceiID.uuidString, $0) }),
        tip: "building", conflicte: &conflicte
    )
    var instantaneeCuEvenimente = Array(instantanee.values)
    let evenimenteLocale = Dictionary(uniqueKeysWithValues: local.instantaneeZilnice.map { ($0.id, $0.evenimenteRPG) })
    for index in instantaneeCuEvenimente.indices {
        instantaneeCuEvenimente[index].evenimenteRPG = evenimenteLocale[instantaneeCuEvenimente[index].id] ?? []
    }
    return RezultatImbinare(
        stare: StareObiceiuri(
            obiceiuri: Array(obiceiuri.values),
            completari: Array(completari.values),
            instantaneeZilnice: instantaneeCuEvenimente,
            pozitiiCladiri: Array(cladiri.values)
        ),
        conflicte: conflicte
    )
}

private func actualizeazaConfirmata(
    anterioara: StareObiceiuri, noua: StareObiceiuri, exceptand cheiExcluse: Set<String>
) -> StareObiceiuri {
    var rezultat = normalizeaza(noua)
    let anterioara = normalizeaza(anterioara)
    let noua = normalizeaza(noua)

    func pastreaza<T: Identifiable & Equatable>(
        _ vechi: [T], _ noi: [T], tip: String, identificator: (T) -> String
    ) -> [T] {
        let noiDupaID = Dictionary(uniqueKeysWithValues: noi.map { (identificator($0), $0) })
        let vechiDupaID = Dictionary(uniqueKeysWithValues: vechi.map { (identificator($0), $0) })
        let toate = Set(noiDupaID.keys).union(vechiDupaID.keys)
        return toate.compactMap { id in
            if cheiExcluse.contains(cheieRevizie(tip: tip, cheie: id)) { return vechiDupaID[id] }
            return noiDupaID[id]
        }
    }

    rezultat.obiceiuri = pastreaza(anterioara.obiceiuri, noua.obiceiuri, tip: "habit") { $0.id.uuidString }
    rezultat.completari = pastreaza(anterioara.completari, noua.completari, tip: "completion") { $0.id }
    rezultat.instantaneeZilnice = pastreaza(anterioara.instantaneeZilnice, noua.instantaneeZilnice, tip: "snapshot") { $0.id }
    rezultat.pozitiiCladiri = pastreaza(anterioara.pozitiiCladiri, noua.pozitiiCladiri, tip: "building") { $0.obiceiID.uuidString }
    return rezultat
}

private func construiesteOperatii(
    local: StareObiceiuri, cloud: StareObiceiuri, revizii: [String: Int64], excluse: Set<String>
) -> [OperatieSincronizare] {
    var rezultat: [OperatieSincronizare] = []
    let obiceiuriLocale = Dictionary(uniqueKeysWithValues: local.obiceiuri.map { ($0.id.uuidString, $0) })
    let obiceiuriCloud = Dictionary(uniqueKeysWithValues: cloud.obiceiuri.map { ($0.id.uuidString, $0) })
    for cheie in Set(obiceiuriLocale.keys).union(obiceiuriCloud.keys).sorted() {
        let revizieCheie = cheieRevizie(tip: "habit", cheie: cheie)
        guard !excluse.contains(revizieCheie), obiceiuriLocale[cheie] != obiceiuriCloud[cheie] else { continue }
        let obicei = obiceiuriLocale[cheie] ?? obiceiuriCloud[cheie]!
        let frecventa = campuriFrecventa(obicei.frecventa)
        let payload = ObiceiSyncPayload(
            id: obicei.id, nume: obicei.nume, tip: obicei.tip.rawValue,
            dificultate: obicei.dificultate?.rawValue, categorie: obicei.categorie?.rawValue,
            obiectiv: obicei.obiectiv, unitate: obicei.unitate.rawValue,
            frecventa: frecventa.tip, tintaSaptamanala: frecventa.tinta,
            dataCrearii: serializeazaData(obicei.dataCrearii), arhivat: !obicei.esteActiv,
            sters: obiceiuriLocale[cheie] == nil
        )
        rezultat.append(OperatieSincronizare(tip: "habit", cheie: cheie, revizieDeBaza: revizii[revizieCheie] ?? 0, date: .obicei(payload)))
    }

    let completariLocale = Dictionary(uniqueKeysWithValues: local.completari.map { ($0.id, $0) })
    let completariCloud = Dictionary(uniqueKeysWithValues: cloud.completari.map { ($0.id, $0) })
    for cheie in Set(completariLocale.keys).union(completariCloud.keys).sorted() {
        let revizieCheie = cheieRevizie(tip: "completion", cheie: cheie)
        guard !excluse.contains(revizieCheie), completariLocale[cheie] != completariCloud[cheie] else { continue }
        let completare = completariLocale[cheie] ?? completariCloud[cheie]!
        let payload = CompletareSyncPayload(
            obiceiID: completare.obiceiID,
            zi: dateaza(completare.zi),
            rezultat: "completed",
            dataCompletarii: serializeazaData(Date()),
            stearsa: completariLocale[cheie] == nil
        )
        rezultat.append(OperatieSincronizare(tip: "completion", cheie: cheie, revizieDeBaza: revizii[revizieCheie] ?? 0, date: .completare(payload)))
    }

    let instantaneeLocale = Dictionary(uniqueKeysWithValues: local.instantaneeZilnice.map { ($0.id, $0) })
    let instantaneeCloud = Dictionary(uniqueKeysWithValues: cloud.instantaneeZilnice.map { ($0.id, $0) })
    for cheie in Set(instantaneeLocale.keys).union(instantaneeCloud.keys).sorted() {
        let revizieCheie = cheieRevizie(tip: "snapshot", cheie: cheie)
        guard !excluse.contains(revizieCheie), instantaneeLocale[cheie] != instantaneeCloud[cheie] else { continue }
        let instantaneu = instantaneeLocale[cheie] ?? instantaneeCloud[cheie]!
        let intrari = instantaneu.intrari.map { intrare in
            let frecventa = intrare.frecventa.map(campuriFrecventa)
            return IntrareSyncPayload(
                obiceiID: intrare.obiceiID, nume: intrare.nume,
                tip: intrare.tip?.rawValue, obiectiv: intrare.obiectiv,
                unitate: intrare.unitate?.rawValue, frecventa: frecventa?.tip,
                tintaSaptamanala: frecventa?.tinta,
                rezultat: intrare.rezultat.rawValue,
                rezultatSaptamanal: intrare.rezultatSaptamanal?.rawValue
            )
        }
        let payload = InstantaneuSyncPayload(
            zi: cheie, esteFinalizat: instantaneu.esteFinalizat,
            intrari: instantaneeLocale[cheie] == nil ? [] : intrari,
            sters: instantaneeLocale[cheie] == nil
        )
        rezultat.append(OperatieSincronizare(tip: "snapshot", cheie: cheie, revizieDeBaza: revizii[revizieCheie] ?? 0, date: .instantaneu(payload)))
    }

    let cladiriLocale = Dictionary(uniqueKeysWithValues: local.pozitiiCladiri.map { ($0.obiceiID.uuidString, $0) })
    let cladiriCloud = Dictionary(uniqueKeysWithValues: cloud.pozitiiCladiri.map { ($0.obiceiID.uuidString, $0) })
    for cheie in Set(cladiriLocale.keys).union(cladiriCloud.keys).sorted() {
        let revizieCheie = cheieRevizie(tip: "building", cheie: cheie)
        guard !excluse.contains(revizieCheie),
              let cladire = cladiriLocale[cheie], cladire != cladiriCloud[cheie]
        else { continue }
        let payload = CladireSyncPayload(obiceiID: cladire.obiceiID, tip: cladire.tipCladire.rawValue, x: cladire.x, y: cladire.y)
        rezultat.append(OperatieSincronizare(tip: "building", cheie: cheie, revizieDeBaza: revizii[revizieCheie] ?? 0, date: .cladire(payload)))
    }

    return rezultat.sorted { ordineTip($0.tip) == ordineTip($1.tip) ? $0.cheie < $1.cheie : ordineTip($0.tip) < ordineTip($1.tip) }
}

private func imparteInLoturi(
    _ operatii: [OperatieSincronizare],
    functieRPC: String = "apply_habit_sync_batch"
) -> [LotSincronizare] {
    stride(from: 0, to: operatii.count, by: 450).map { inceput in
        LotSincronizare(
            pOperationID: UUID(),
            pOperations: Array(operatii[inceput..<min(inceput + 450, operatii.count)]),
            functieRPC: functieRPC
        )
    }
}

private func ordineTip(_ tip: String) -> Int {
    switch tip { case "habit": 0; case "completion": 1; case "snapshot": 2; default: 3 }
}

private func campuriFrecventa(_ frecventa: FrecventaObicei) -> (tip: String, tinta: Int?) {
    switch frecventa {
    case .zilnica: ("zilnica", nil)
    case let .saptamanala(tinta): ("saptamanala", tinta)
    }
}
