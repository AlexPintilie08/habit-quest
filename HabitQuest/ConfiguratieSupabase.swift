import Foundation
import Observation
import Supabase

enum RezultatConectivitateSupabase: Equatable {
    case configurareLipsa
    case conectat
    case faraConexiune
    case serviciuIndisponibil
}

enum ConfiguratieSupabase {
    private static let urlString = Bundle.main.object(forInfoDictionaryKey: "SupabaseURL") as? String ?? ""
    private static let cheiePublicabila = Bundle.main.object(forInfoDictionaryKey: "SupabasePublishableKey") as? String ?? ""

    static let client: SupabaseClient? = {
        guard let url = urlConfigurata else { return nil }
        return SupabaseClient(supabaseURL: url, supabaseKey: cheiePublicabila)
    }()

    private static var urlConfigurata: URL? {
        guard cheiePublicabila.hasPrefix("sb_publishable_"),
              cheiePublicabila.count > "sb_publishable_".count,
              !cheiePublicabila.localizedCaseInsensitiveContains("replace_me"),
              var componente = URLComponents(string: urlString),
              componente.scheme == "https",
              componente.host != nil,
              componente.host != "your-project.supabase.co"
        else { return nil }

        componente.path = ""
        return componente.url
    }

    static func verificaConectivitatea() async -> RezultatConectivitateSupabase {
        guard let baza = urlConfigurata else { return .configurareLipsa }

        var componente = URLComponents(url: baza, resolvingAgainstBaseURL: false)
        componente?.path = "/auth/v1/health"
        guard let adresa = componente?.url else { return .configurareLipsa }

        var cerere = URLRequest(url: adresa)
        cerere.httpMethod = "GET"
        cerere.cachePolicy = .reloadIgnoringLocalCacheData
        cerere.timeoutInterval = 10
        cerere.setValue(cheiePublicabila, forHTTPHeaderField: "apikey")

        do {
            let (_, raspuns) = try await URLSession.shared.data(for: cerere)
            guard let raspunsHTTP = raspuns as? HTTPURLResponse,
                  (200..<300).contains(raspunsHTTP.statusCode)
            else { return .serviciuIndisponibil }
            return .conectat
        } catch let eroare as URLError {
            switch eroare.code {
            case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .timedOut, .dataNotAllowed:
                return .faraConexiune
            default:
                return .serviciuIndisponibil
            }
        } catch {
            return .serviciuIndisponibil
        }
    }
}

struct ProfilLocalHabitQuest: Identifiable {
    let identificator: String
    let esteDemo: Bool
    let defaults: UserDefaults
    let fisierObiceiuri: URL

    var id: String { identificator }

    static let demo = ProfilLocalHabitQuest(identificator: "demo", esteDemo: true)

    static func cont(_ utilizatorID: UUID) -> ProfilLocalHabitQuest {
        ProfilLocalHabitQuest(identificator: utilizatorID.uuidString.lowercased(), esteDemo: false)
    }

    private init(identificator: String, esteDemo: Bool) {
        self.identificator = identificator
        self.esteDemo = esteDemo
        defaults = esteDemo
            ? .standard
            : UserDefaults(suiteName: "com.alexpintilie.habitquest.profile.\(identificator)")!

        let directorAplicatie = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? URL(fileURLWithPath: NSHomeDirectory())
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        let directorHabitQuest = directorAplicatie
            .appendingPathComponent("HabitQuest", isDirectory: true)

        if esteDemo {
            // Păstrează fișierul local existent în profilul Demo.
            fisierObiceiuri = directorHabitQuest.appendingPathComponent("obiceiuri.json")
        } else {
            fisierObiceiuri = directorHabitQuest
            .appendingPathComponent("Profiles", isDirectory: true)
            .appendingPathComponent(identificator, isDirectory: true)
            .appendingPathComponent("obiceiuri.json")
        }
    }
}

@MainActor
@Observable
final class GestionarAutentificare {
    static let URLIntoarcere = URL(string: "habitquest://auth/callback")!

    private(set) var sesiune: Session?
    private(set) var esteInitializat: Bool
    private(set) var proceseaza = false
    private(set) var mesaj: String?
    private(set) var necesitaParolaNoua = false

    @ObservationIgnored private let client: SupabaseClient?
    @ObservationIgnored private var sarcinaAscultare: Task<Void, Never>?

    var esteConfigurat: Bool { client != nil }

    init(client: SupabaseClient? = ConfiguratieSupabase.client) {
        self.client = client
        esteInitializat = client == nil

        guard let client else { return }
        let schimbari = client.auth.authStateChanges
        sarcinaAscultare = Task { [weak self] in
            for await (eveniment, sesiune) in schimbari {
                guard !Task.isCancelled, let self else { return }
                self.sesiune = sesiune
                self.esteInitializat = true

                if eveniment == .passwordRecovery {
                    self.necesitaParolaNoua = true
                } else if eveniment == .signedOut {
                    self.necesitaParolaNoua = false
                }
            }
        }
    }

    func autentifica(email: String, parola: String) async {
        guard let client else {
            mesaj = "Autentificarea online nu este configurată pe acest dispozitiv."
            return
        }

        proceseaza = true
        mesaj = nil
        defer { proceseaza = false }

        do {
            sesiune = try await client.auth.signIn(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: parola
            )
        } catch {
            mesaj = "Nu am putut autentifica acest cont. Verifică datele și conexiunea, apoi încearcă din nou."
        }
    }

    func inregistreaza(email: String, parola: String) async {
        guard let client else {
            mesaj = "Autentificarea online nu este configurată pe acest dispozitiv."
            return
        }

        proceseaza = true
        mesaj = nil
        defer { proceseaza = false }

        do {
            let raspuns = try await client.auth.signUp(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: parola,
                redirectTo: Self.URLIntoarcere
            )

            if let sesiuneNoua = raspuns.session {
                sesiune = sesiuneNoua
            } else {
                mesaj = "Contul a fost creat. Verifică emailul pentru confirmare și deschide linkul pe acest dispozitiv."
            }
        } catch {
            mesaj = "Nu am putut crea contul. Verifică adresa, parola și conexiunea, apoi încearcă din nou."
        }
    }

    func solicitaResetareaParolei(email: String) async {
        guard let client else {
            mesaj = "Autentificarea online nu este configurată pe acest dispozitiv."
            return
        }

        proceseaza = true
        mesaj = nil
        defer { proceseaza = false }

        do {
            try await client.auth.resetPasswordForEmail(
                email.trimmingCharacters(in: .whitespacesAndNewlines),
                redirectTo: Self.URLIntoarcere
            )
            mesaj = "Dacă există un cont pentru această adresă, vei primi un email cu pașii următori."
        } catch {
            mesaj = "Nu am putut trimite emailul de resetare. Verifică adresa și conexiunea."
        }
    }

    func salveazaParolaNoua(_ parola: String) async {
        guard let client else {
            mesaj = "Autentificarea online nu este configurată pe acest dispozitiv."
            return
        }

        proceseaza = true
        mesaj = nil
        defer { proceseaza = false }

        do {
            _ = try await client.auth.update(user: UserAttributes(password: parola))
            necesitaParolaNoua = false
            mesaj = nil
        } catch {
            mesaj = "Nu am putut salva parola nouă. Încearcă din nou."
        }
    }

    func deconecteaza() async {
        guard let client else { return }
        proceseaza = true
        mesaj = nil
        defer { proceseaza = false }

        do {
            try await client.auth.signOut()
            sesiune = nil
            necesitaParolaNoua = false
        } catch {
            mesaj = "Nu am putut încheia sesiunea. Verifică conexiunea și încearcă din nou."
        }
    }

    func gestioneazaLinkul(_ url: URL) {
        client?.handle(url)
    }

    func curataMesajul() {
        mesaj = nil
    }
}
