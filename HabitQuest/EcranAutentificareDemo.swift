import SwiftUI

struct EcranAutentificareDemo: View {
    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dynamicTypeSize) private var marimeText
    @AppStorage("vibratiiActive") private var vibratiiActive = true

    let autentificaDemo: () -> Void

    var body: some View {
        GeometryReader { geometrie in
            let inaltimeImagine = min(max(geometrie.size.height * 0.34, 180), 280)
            let latimeImagine = min(
                inaltimeImagine * 1122 / 1402,
                max(0, geometrie.size.width - SpatiiHabitQuest.margineEcran * 2)
            )

            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)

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

                        Text("Aventura ta incepe aici")
                            .font(TipografieHabitQuest.corp)
                            .foregroundStyle(culori.textSecundar)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, SpatiiHabitQuest.normal)
                    .padding(.bottom, SpatiiHabitQuest.sectiune)

                    VStack(spacing: 0) {
                        randIndisponibil("Continue with Apple", simbol: "apple.logo")
                        Divider().padding(.leading, 48)
                        randIndisponibil("Continue with Google", sigla: "SiglaGoogle")
                        Divider().padding(.leading, 48)
                        randIndisponibil("Continue with Facebook", sigla: "SiglaFacebook")
                        Divider().padding(.leading, 48)
                        randIndisponibil("Sign in with Microsoft", sigla: "SiglaMicrosoft")
                    }
                    .padding(.horizontal, SpatiiHabitQuest.normal)
                    .background(
                        culori.suprafataSecundara,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )

                    butonLoginDemo
                        .padding(.top, SpatiiHabitQuest.sectiune)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.vertical, SpatiiHabitQuest.sectiune)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geometrie.size.height)
            }
            .scrollIndicators(.hidden)
        }
        .background(culori.fundalPrincipal.ignoresSafeArea())
    }

    private var butonLoginDemo: some View {
        Button {
            FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
            autentificaDemo()
        } label: {
            Label("Login Demo", systemImage: "house.fill")
                .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                .foregroundStyle(culori.textPeAccent)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(culori.actiune)
    }

    @ViewBuilder
    private func randIndisponibil(
        _ titlu: String,
        sigla: String? = nil,
        simbol: String? = nil
    ) -> some View {
        HStack(spacing: SpatiiHabitQuest.normal) {
            Group {
                if let sigla {
                    Image(sigla)
                        .resizable()
                        .renderingMode(.original)
                        .scaledToFit()
                } else if let simbol {
                    Image(systemName: simbol)
                        .resizable()
                        .renderingMode(.original)
                        .scaledToFit()
                        .padding(SpatiiHabitQuest.mic)
                        .foregroundStyle(culori.textPrincipal)
                }
            }
            .frame(width: 28, height: 28)
            .accessibilityHidden(true)

            let asezare = marimeText.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: SpatiiHabitQuest.compact))
                : AnyLayout(HStackLayout(spacing: SpatiiHabitQuest.compact))

            asezare {
                Text(titlu)
                    .font(TipografieHabitQuest.corp.weight(.medium))
                    .foregroundStyle(culori.textPrincipal)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Label("Indisponibil", systemImage: "lock.fill")
                    .font(TipografieHabitQuest.detaliu)
                    .foregroundStyle(culori.textSecundar)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 54)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(titlu), indisponibil momentan")
    }
}
