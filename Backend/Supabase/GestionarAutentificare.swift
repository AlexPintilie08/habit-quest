import Foundation
import Observation
import Supabase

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
