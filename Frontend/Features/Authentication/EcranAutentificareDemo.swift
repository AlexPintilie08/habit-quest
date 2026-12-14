import SwiftUI

private enum ModAutentificare {
    case conectare
    case inregistrare
}

struct EcranAutentificare: View {
    @Environment(\.culoriHabitQuest) private var culori
    @AppStorage("vibratiiActive") private var vibratiiActive = true

    let autentificare: GestionarAutentificare
    let continuaDemo: () -> Void

    @State private var email = ""
    @State private var parola = ""
    @State private var confirmaParola = ""
    @State private var mod = ModAutentificare.conectare
    @State private var afiseazaResetare = false

    private var esteInregistrare: Bool { mod == .inregistrare }
    private var formularValid: Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !parola.isEmpty
            && (!esteInregistrare || parola == confirmaParola)
    }

    var body: some View {
        GeometryReader { geometrie in
            let inaltimeImagine = min(max(geometrie.size.height * 0.3, 150), 250)
            let latimeImagine = min(
                inaltimeImagine * 1122 / 1402,
                max(0, geometrie.size.width - SpatiiHabitQuest.margineEcran * 2)
            )

            ScrollView {
                VStack(spacing: 0) {
                    Image("IlustratieCastelPoveste")
                        .resizable()
                        .scaledToFit()
                        .frame(width: latimeImagine, height: latimeImagine * 1402 / 1122)
                        .accessibilityHidden(true)

                    VStack(spacing: SpatiiHabitQuest.mic) {
                        Text("Habit Quest")
                            .font(TipografieHabitQuest.titluMare)
                            .foregroundStyle(culori.textPrincipal)
                            .accessibilityAddTraits(.isHeader)

                        Text(esteInregistrare ? "Creează-ți contul" : "Aventura ta începe aici")
                            .font(TipografieHabitQuest.corp)
                            .foregroundStyle(culori.textSecundar)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, SpatiiHabitQuest.normal)
                    .padding(.bottom, SpatiiHabitQuest.sectiune)

                    VStack(spacing: SpatiiHabitQuest.normal) {
                        campAutentificare(
                            TextField(
                                "Email",
                                text: $email,
                                prompt: Text("Email").foregroundStyle(culori.textSecundar)
                            )
                        )
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.next)

                        campAutentificare(
                            SecureField(
                                "Parolă",
                                text: $parola,
                                prompt: Text("Parolă").foregroundStyle(culori.textSecundar)
                            )
                        )
                            .textContentType(esteInregistrare ? .newPassword : .password)
                            .submitLabel(esteInregistrare ? .next : .go)

                        if esteInregistrare {
                            campAutentificare(
                                SecureField(
                                    "Confirmă parola",
                                    text: $confirmaParola,
                                    prompt: Text("Confirmă parola").foregroundStyle(culori.textSecundar)
                                )
                            )
                                .textContentType(.newPassword)
                                .submitLabel(.go)
                        }

                        if let mesaj = autentificare.mesaj {
                            Text(mesaj)
                                .font(TipografieHabitQuest.detaliu)
                                .foregroundStyle(culori.textSecundar)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityAddTraits(.updatesFrequently)
                        }

                        if !autentificare.esteConfigurat {
                            Label(
                                "Conectarea online nu este configurată. Modul Demo rămâne disponibil.",
                                systemImage: "info.circle"
                            )
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        butonAutentificare

                        if !esteInregistrare && autentificare.esteConfigurat {
                            Button("Ai uitat parola?") {
                                autentificare.curataMesajul()
                                afiseazaResetare = true
                            }
                        }

                        Button(esteInregistrare ? "Am deja un cont" : "Creează un cont") {
                            autentificare.curataMesajul()
                            mod = esteInregistrare ? .conectare : .inregistrare
                            parola = ""
                            confirmaParola = ""
                        }
                        .font(TipografieHabitQuest.detaliu.weight(.medium))
                    }
                    .padding(.horizontal, SpatiiHabitQuest.normal)

                    Button {
                        FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
                        continuaDemo()
                    } label: {
                        Label("Continuă în Demo", systemImage: "house.fill")
                            .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                            .foregroundStyle(culori.textPeAccent)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(culori.actiune)
                    .padding(.top, SpatiiHabitQuest.sectiune)

                    Spacer(minLength: SpatiiHabitQuest.sectiune)
                }
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.vertical, SpatiiHabitQuest.normal)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .sheet(isPresented: $afiseazaResetare) {
            NavigationStack {
                EcranResetareParola(autentificare: autentificare, email: email)
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var butonAutentificare: some View {
        let esteDisponibil = formularValid && !autentificare.proceseaza && autentificare.esteConfigurat

        return Button {
            FeedbackHabitQuest.reda(.selectie, activ: vibratiiActive)
            Task {
                if esteInregistrare {
                    await autentificare.inregistreaza(email: email, parola: parola)
                } else {
                    await autentificare.autentifica(email: email, parola: parola)
                }
            }
        } label: {
            Group {
                if autentificare.proceseaza {
                    ProgressView()
                        .tint(culori.textPeAccent)
                } else {
                    Text(esteInregistrare ? "Creează cont" : "Autentificare")
                }
            }
            .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
            .foregroundStyle(esteDisponibil ? culori.textPeAccent : culori.textPrincipal)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(esteDisponibil ? culori.actiune : culori.suprafataAlternativa)
        .disabled(!esteDisponibil)
    }

    private func campAutentificare<Camp: View>(_ camp: Camp) -> some View {
        camp
            .font(TipografieHabitQuest.corp)
            .foregroundStyle(culori.textPrincipal)
            .tint(culori.actiune)
            .textFieldStyle(.plain)
            .padding(.horizontal, SpatiiHabitQuest.normal)
            .frame(minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
            .background(
                culori.suprafataSecundara,
                in: RoundedRectangle(cornerRadius: RazeHabitQuest.control)
            )
            .overlay {
                RoundedRectangle(cornerRadius: RazeHabitQuest.control)
                    .stroke(culori.separator, lineWidth: 0.7)
            }
    }
}

private struct EcranResetareParola: View {
    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dismiss) private var inchide

    let autentificare: GestionarAutentificare
    @State var email: String

    var body: some View {
        Form {
            Section {
                TextField("Email", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                if let mesaj = autentificare.mesaj {
                    Text(mesaj)
                        .foregroundStyle(culori.textSecundar)
                }

                Button {
                    Task {
                        await autentificare.solicitaResetareaParolei(email: email)
                    }
                } label: {
                    if autentificare.proceseaza {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("Trimite linkul de resetare")
                            .frame(maxWidth: .infinity)
                    }
                }
                .disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                          || autentificare.proceseaza
                          || !autentificare.esteConfigurat)
            } footer: {
                Text("Dacă există un cont pentru această adresă, vei primi un email cu pașii următori.")
            }
        }
        .fundalListaHabitQuest()
        .navigationTitle("Resetare parolă")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Gata") { inchide() }
            }
        }
    }
}

struct EcranParolaNoua: View {
    @Environment(\.culoriHabitQuest) private var culori
    @State private var parola = ""
    @State private var confirmaParola = ""

    let autentificare: GestionarAutentificare

    var body: some View {
        VStack(spacing: SpatiiHabitQuest.normal) {
            Text("Alege o parolă nouă")
                .font(TipografieHabitQuest.titlu)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)

            SecureField("Parolă nouă", text: $parola)
                .textContentType(.newPassword)
                .textFieldStyle(.roundedBorder)

            SecureField("Confirmă parola", text: $confirmaParola)
                .textContentType(.newPassword)
                .textFieldStyle(.roundedBorder)

            if let mesaj = autentificare.mesaj {
                Text(mesaj)
                    .font(TipografieHabitQuest.detaliu)
                    .foregroundStyle(culori.textSecundar)
            }

            Button {
                Task { await autentificare.salveazaParolaNoua(parola) }
            } label: {
                if autentificare.proceseaza {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                } else {
                    Text("Salvează parola")
                        .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(parola.isEmpty || parola != confirmaParola || autentificare.proceseaza)
        }
        .padding(SpatiiHabitQuest.margineEcran)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(culori.fundalPrincipal.ignoresSafeArea())
    }
}
