import Foundation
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
