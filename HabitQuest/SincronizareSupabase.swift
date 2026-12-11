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
        actualizeazaStareaDinJurnal()
    }

    var dataUltimeiSincronizari: Date? { jurnal.ultimaSincronizare }
    var necesitaImportLocal: Bool { jurnal.importLocalNecesara }
    var areConflicte: Bool { !jurnal.conflicte.isEmpty }

    func porneste() {
        aplicatiaEsteActiva = true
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
            jurnal.reviziile = cloud.reviziile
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
            jurnal.stareConfirmata = normalizeaza(gestionar.stare)
            jurnal.reviziile = cloud.reviziile
            jurnal.conflicte.removeAll()
            jurnal.importLocalNecesara = false
            jurnal.loturi.removeAll()
            salveazaJurnal()
            stare = .sincronizata(Date())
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
            jurnal.reviziile = cloud.reviziile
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
            let local = normalizeaza(gestionar.stare)

            guard let confirmata = jurnal.stareConfirmata else {
                if !cloud.areDateAplicatie && esteGoala(local) {
                    jurnal.stareConfirmata = cloud.stare
                    jurnal.reviziile = cloud.reviziile
                    jurnal.ultimaSincronizare = Date()
                    salveazaJurnal()
                    stare = .sincronizata(jurnal.ultimaSincronizare!)
                    marcheazaConexiuneaReusita()
                } else if esteGoala(local) && cloud.areDateAplicatie {
                    aplica(cloud.stare)
                    jurnal.stareConfirmata = normalizeaza(gestionar.stare)
                    jurnal.reviziile = cloud.reviziile
                    jurnal.ultimaSincronizare = Date()
                    salveazaJurnal()
                    stare = .sincronizata(jurnal.ultimaSincronizare!)
                    marcheazaConexiuneaReusita()
                } else if !esteGoala(local) && !cloud.areDateAplicatie {
                    jurnal.importLocalNecesara = true
                    jurnal.reviziile = cloud.reviziile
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
            jurnal.reviziile = cloud.reviziile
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
                    "apply_habit_sync_batch",
                    params: lot
                ).execute().value
                try Task.checkCancellation()
                guard sesiuneaEsteValida else { stare = .inactiva; return false }

                for aplicata in rezultat.aplicate {
                    jurnal.reviziile[cheieRevizie(tip: aplicata.tip, cheie: aplicata.cheie)] = aplicata.revizie
                }
                jurnal.conflicte.formUnion(rezultat.conflicte.map {
                    cheieRevizie(tip: $0.tip, cheie: $0.cheie)
                })
                jurnal.loturi.removeFirst()
                salveazaJurnal()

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

        return try await DateCloud(
            obiceiuri: obiceiuri,
            completari: completari,
            instantanee: instantanee,
            intrari: intrari,
            cladiri: cladiri
        )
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

    private func pornesteRealtime() async {
        guard sesiuneaEsteValida, canal == nil else { return }
        let canalNou = client.channel("habit-sync-\(utilizatorID.uuidString)")
        let tabele = ["habits", "habit_completions", "daily_snapshots", "daily_snapshot_entries", "village_buildings"]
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
        else if !jurnal.loturi.isEmpty { stare = .inAsteptare }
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

private struct JurnalSincronizare: Codable {
    var stareConfirmata: StareObiceiuri?
    var reviziile: [String: Int64] = [:]
    var loturi: [LotSincronizare] = []
    var conflicte: Set<String> = []
    var importLocalNecesara = false
    var ultimaSincronizare: Date?

    private static let cheie = "habitquest.sync.journal.v1"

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

private struct LotSincronizare: Codable {
    let pOperationID: UUID
    let pOperations: [OperatieSincronizare]

    enum CodingKeys: String, CodingKey {
        case pOperationID = "p_operation_id"
        case pOperations = "p_operations"
    }
}

private struct OperatieSincronizare: Codable {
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

private enum PayloadSincronizare: Encodable {
    case obicei(ObiceiSyncPayload)
    case completare(CompletareSyncPayload)
    case instantaneu(InstantaneuSyncPayload)
    case cladire(CladireSyncPayload)

    func encode(to encoder: Encoder) throws {
        switch self {
        case let .obicei(valoare): try valoare.encode(to: encoder)
        case let .completare(valoare): try valoare.encode(to: encoder)
        case let .instantaneu(valoare): try valoare.encode(to: encoder)
        case let .cladire(valoare): try valoare.encode(to: encoder)
        }
    }
}

private struct ObiceiSyncPayload: Codable {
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

private struct CompletareSyncPayload: Codable {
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

private struct IntrareSyncPayload: Codable {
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

private struct InstantaneuSyncPayload: Codable {
    let zi: String
    let esteFinalizat: Bool
    let intrari: [IntrareSyncPayload]
    let sters: Bool

    enum CodingKeys: String, CodingKey {
        case zi = "snapshot_date", esteFinalizat = "is_finalized", intrari = "entries", sters = "deleted"
    }
}

private struct CladireSyncPayload: Codable {
    let obiceiID: UUID
    let tip: String
    let x: Double
    let y: Double

    enum CodingKeys: String, CodingKey {
        case obiceiID = "habit_id", tip = "building_type", x = "position_x", y = "position_y"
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

private struct DateCloud {
    let stare: StareObiceiuri
    let reviziile: [String: Int64]
    let areDateAplicatie: Bool

    init(
        obiceiuri: [RandObiceiRemote],
        completari: [RandCompletareRemote],
        instantanee: [RandInstantaneuRemote],
        intrari: [RandIntrareInstantaneuRemote],
        cladiri: [RandCladireRemote]
    ) throws {
        var revizii: [String: Int64] = [:]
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

private func imparteInLoturi(_ operatii: [OperatieSincronizare]) -> [LotSincronizare] {
    stride(from: 0, to: operatii.count, by: 450).map { inceput in
        LotSincronizare(pOperationID: UUID(), pOperations: Array(operatii[inceput..<min(inceput + 450, operatii.count)]))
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
